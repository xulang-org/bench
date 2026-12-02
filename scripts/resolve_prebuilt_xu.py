#!/usr/bin/env python3
"""Resolve and verify published Xu Release compilers for benchmark runs."""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tarfile
import tempfile
import zipfile

REQUIRED_TARGETS = (
    "macos-arm64",
    "linux-arm64",
    "windows-arm64",
    "macos-x64",
    "linux-x64",
    "windows-x64",
)
HEX64_RE = re.compile(r"^[0-9a-f]{64}$")
TAG_RE = re.compile(r"^v[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?$")


def archive_name(tag: str, target: str) -> str:
    ext = ".zip" if target.startswith("windows-") else ".tar.gz"
    return f"xu-{tag}-{target}{ext}"


def parse_sha256sums(text: str) -> dict[str, str]:
    sums: dict[str, str] = {}
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split(None, 1)
        if len(parts) != 2:
            raise ValueError(f"invalid SHA256SUMS line: {line!r}")
        digest, name = parts[0].lower(), parts[1].strip().lstrip("*")
        if not HEX64_RE.fullmatch(digest):
            raise ValueError(f"invalid SHA256 digest for {name!r}: {digest!r}")
        sums[Path(name).name] = digest
    return sums


def has_all_target_archives(sums: dict[str, str], tag: str) -> bool:
    return all(archive_name(tag, target) in sums for target in REQUIRED_TARGETS)


def sha256_bytes(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        while chunk := fh.read(1024 * 1024):
            h.update(chunk)
    return h.hexdigest()


def read_closure_sha256(xu_root: Path) -> str:
    proc = subprocess.run(
        [sys.executable, str(xu_root / "scripts" / "check_bootstrap_xu_boundary.py"), "--strict-freeze", "--json"],
        cwd=xu_root,
        capture_output=True,
        text=True,
        check=True,
    )
    manifest = json.loads(proc.stdout)["source_manifest"]
    if not manifest.get("complete"):
        raise ValueError("xu source closure is incomplete")
    closure = str(manifest["closure_sha256"]).lower()
    if not HEX64_RE.fullmatch(closure):
        raise ValueError(f"invalid source closure digest: {closure!r}")
    return closure


def validate_provenance(metadata: dict, *, expected_version: str, expected_target: str, expected_closure: str) -> dict:
    if metadata.get("version") != expected_version:
        raise ValueError(f"bundle version mismatch: {metadata.get('version')!r} != {expected_version!r}")
    if metadata.get("target") != expected_target:
        raise ValueError(f"bundle target mismatch: {metadata.get('target')!r} != {expected_target!r}")
    if metadata.get("lane") != "product":
        raise ValueError(f"bundle lane mismatch: {metadata.get('lane')!r} != 'product'")
    prov = metadata.get("provenance")
    if not isinstance(prov, dict):
        raise ValueError("bundle.json missing verified provenance metadata")
    for field in ("source_closure_sha256", "seed_sha256", "host_compiler_sha256"):
        val = str(prov.get(field, "")).lower()
        if not HEX64_RE.fullmatch(val):
            raise ValueError(f"invalid provenance {field}: {val!r}")
    if prov["source_closure_sha256"] != expected_closure:
        raise ValueError(
            f"provenance source_closure_sha256 mismatch: {prov['source_closure_sha256']} != {expected_closure}"
        )
    if prov.get("fixed_point_pair") not in ("gen2_gen3", "gen3_gen4"):
        raise ValueError(f"invalid provenance fixed_point_pair: {prov.get('fixed_point_pair')!r}")
    return prov


def extract_verified_binary(
    archive_path: Path,
    *,
    expected_archive_sha256: str,
    expected_version: str,
    expected_target: str,
    expected_closure: str,
) -> tuple[bytes, str, dict]:
    actual_archive_sha = sha256_file(archive_path)
    if actual_archive_sha != expected_archive_sha256:
        raise ValueError(f"archive sha256 mismatch for {archive_path.name}: {actual_archive_sha} != {expected_archive_sha256}")

    exe_name = "xu.exe" if expected_target.startswith("windows-") else "xu"
    bin_rel = f"bin/{exe_name}"
    meta_bytes: bytes | None = None
    exe_bytes: bytes | None = None

    def match_relative(member_name: str) -> str:
        parts = PurePosixPath(member_name.replace("\\", "/")).parts
        if len(parts) < 2 or ".." in parts:
            return ""
        return "/".join(parts[1:])

    if archive_path.suffix == ".zip":
        with zipfile.ZipFile(archive_path) as zf:
            for info in zf.infolist():
                if info.is_dir():
                    continue
                rel = match_relative(info.filename)
                if rel == "bundle.json":
                    meta_bytes = zf.read(info)
                elif rel == bin_rel:
                    exe_bytes = zf.read(info)
    else:
        with tarfile.open(archive_path, "r:gz") as tf:
            for member in tf.getmembers():
                if not member.isfile():
                    continue
                rel = match_relative(member.name)
                if rel == "bundle.json":
                    fh = tf.extractfile(member)
                    meta_bytes = fh.read() if fh is not None else None
                elif rel == bin_rel:
                    fh = tf.extractfile(member)
                    exe_bytes = fh.read() if fh is not None else None

    if meta_bytes is None:
        raise ValueError(f"{archive_path.name} missing bundle.json")
    if exe_bytes is None:
        raise ValueError(f"{archive_path.name} missing {bin_rel}")

    metadata = json.loads(meta_bytes.decode("utf-8"))
    prov = validate_provenance(
        metadata,
        expected_version=expected_version,
        expected_target=expected_target,
        expected_closure=expected_closure,
    )
    compiler_sha = sha256_bytes(exe_bytes)
    recorded_bin_sha = metadata.get("binaries", {}).get(exe_name)
    recorded_file_sha = metadata.get("files", {}).get(bin_rel)
    if compiler_sha != recorded_bin_sha or compiler_sha != recorded_file_sha:
        raise ValueError(
            f"compiler sha256 mismatch inside {archive_path.name}: {compiler_sha} vs binaries={recorded_bin_sha} files={recorded_file_sha}"
        )
    return exe_bytes, compiler_sha, prov


def build_compiler_identity(
    *,
    xu_commit: str,
    bench_commit: str,
    xu_version: str,
    target: str,
    compiler_sha256: str,
    provenance: dict,
) -> dict:
    return {
        "xu_commit": xu_commit,
        "bench_commit": bench_commit,
        "xu_version": xu_version,
        "target": target,
        "compiler_sha256": compiler_sha256,
        "source_closure_sha256": provenance["source_closure_sha256"],
        "seed_sha256": provenance["seed_sha256"],
        "fixed_point_pair": provenance["fixed_point_pair"],
    }


def _gh_api_json(endpoint: str) -> dict:
    out = subprocess.check_output(["gh", "api", endpoint], text=True)
    return json.loads(out)


def _resolve_tag_commit(xu_repo: str, tag: str) -> str:
    ref = _gh_api_json(f"repos/{xu_repo}/git/ref/tags/{tag}")
    obj = ref["object"]
    if obj["type"] == "tag":
        tag_obj = _gh_api_json(f"repos/{xu_repo}/git/tags/{obj['sha']}")
        return str(tag_obj["object"]["sha"]).lower()
    return str(obj["sha"]).lower()


def _download_release_assets(xu_repo: str, tag: str, out_dir: Path, patterns: list[str]) -> None:
    cmd = ["gh", "release", "download", tag, "-R", xu_repo, "-D", str(out_dir), "--clobber"]
    for pat in patterns:
        cmd.extend(["-p", pat])
    subprocess.run(cmd, check=True)


def probe_prebuilt_tag(xu_repo: str, xu_commit: str, xu_root: Path) -> str:
    version = (xu_root / "VERSION").read_text(encoding="utf-8").strip()
    tag = f"v{version}"
    if not TAG_RE.fullmatch(tag):
        return ""
    try:
        release = _gh_api_json(f"repos/{xu_repo}/releases/tags/{tag}")
    except subprocess.CalledProcessError:
        return ""
    if release.get("draft") or release.get("prerelease"):
        return ""
    try:
        if _resolve_tag_commit(xu_repo, tag) != xu_commit.lower():
            return ""
        closure = read_closure_sha256(xu_root)
        with tempfile.TemporaryDirectory(prefix="xu-prebuilt-probe-") as tmp:
            tdir = Path(tmp)
            probe_target = "linux-x64"
            probe_arch = archive_name(tag, probe_target)
            _download_release_assets(xu_repo, tag, tdir, ["SHA256SUMS", probe_arch])
            sums = parse_sha256sums((tdir / "SHA256SUMS").read_text(encoding="utf-8"))
            if not has_all_target_archives(sums, tag):
                return ""
            extract_verified_binary(
                tdir / probe_arch,
                expected_archive_sha256=sums[probe_arch],
                expected_version=version,
                expected_target=probe_target,
                expected_closure=closure,
            )
    except Exception as exc:
        print(f"prebuilt-probe: falling back to source build ({exc})", file=sys.stderr)
        return ""
    return tag


def fetch_prebuilt_compiler(
    *,
    xu_repo: str,
    tag: str,
    target: str,
    xu_commit: str,
    xu_root: Path,
    bench_root: Path,
    out_dir: Path,
) -> Path:
    version = (xu_root / "VERSION").read_text(encoding="utf-8").strip()
    if tag != f"v{version}":
        raise ValueError(f"release tag {tag!r} does not match VERSION {version!r}")
    if _resolve_tag_commit(xu_repo, tag) != xu_commit.lower():
        raise ValueError(f"tag {tag!r} no longer resolves to {xu_commit}")
    closure = read_closure_sha256(xu_root)
    arch = archive_name(tag, target)

    out_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="xu-prebuilt-fetch-") as tmp:
        tdir = Path(tmp)
        _download_release_assets(xu_repo, tag, tdir, ["SHA256SUMS", arch])
        sums = parse_sha256sums((tdir / "SHA256SUMS").read_text(encoding="utf-8"))
        if arch not in sums:
            raise ValueError(f"SHA256SUMS missing {arch}")
        exe_bytes, compiler_sha, prov = extract_verified_binary(
            tdir / arch,
            expected_archive_sha256=sums[arch],
            expected_version=version,
            expected_target=target,
            expected_closure=closure,
        )

    exe_name = "xu.exe" if target.startswith("windows-") else "xu"
    dest_bin = out_dir / exe_name
    dest_bin.write_bytes(exe_bytes)
    if not target.startswith("windows-"):
        dest_bin.chmod(0o755)

    bench_commit = subprocess.check_output(["git", "-C", str(bench_root), "rev-parse", "HEAD"], text=True).strip()
    identity = build_compiler_identity(
        xu_commit=xu_commit,
        bench_commit=bench_commit,
        xu_version=version,
        target=target,
        compiler_sha256=compiler_sha,
        provenance=prov,
    )
    (out_dir / "compiler-identity.json").write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(identity, indent=2))
    return dest_bin


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument("--probe", action="store_true", help="check whether an official release binary with matching provenance exists")
    mode.add_argument("--fetch", action="store_true", help="download and verify a target binary + write compiler-identity.json")
    ap.add_argument("--xu-repo", default="xulang-org/xu")
    ap.add_argument("--xu-commit", required=True)
    ap.add_argument("--xu-root", type=Path, required=True)
    ap.add_argument("--tag", default="")
    ap.add_argument("--target", default="")
    ap.add_argument("--bench-root", type=Path, default=Path("."))
    ap.add_argument("--out-dir", type=Path, default=Path("../bench-compiler"))
    ap.add_argument("--github-output", type=Path)
    args = ap.parse_args()

    if args.probe:
        tag = probe_prebuilt_tag(args.xu_repo, args.xu_commit, args.xu_root.resolve())
        if args.github_output:
            with args.github_output.open("a", encoding="utf-8") as fh:
                fh.write(f"prebuilt_tag={tag}\n")
        print(f"prebuilt_tag={tag}")
        return 0

    if not args.tag or not args.target:
        ap.error("--fetch requires --tag and --target")
    fetch_prebuilt_compiler(
        xu_repo=args.xu_repo,
        tag=args.tag,
        target=args.target,
        xu_commit=args.xu_commit,
        xu_root=args.xu_root.resolve(),
        bench_root=args.bench_root.resolve(),
        out_dir=args.out_dir,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
