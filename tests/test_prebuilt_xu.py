import io
import json
from pathlib import Path
import sys
import tarfile
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import resolve_prebuilt_xu as rp


def _build_bundle_archive(
    dest: Path,
    *,
    version: str = "0.16.8",
    target: str = "linux-x64",
    lane: str = "product",
    closure: str = "a" * 64,
    include_provenance: bool = True,
    tamper_binary: bool = False,
) -> tuple[bytes, dict]:
    exe_name = "xu.exe" if target.startswith("windows-") else "xu"
    bin_bytes = b"fake-xu-binary-" + target.encode("utf-8")
    bin_sha = rp.sha256_bytes(bin_bytes)
    recorded_sha = ("f" * 64) if tamper_binary else bin_sha
    bundle = {
        "schema": 1,
        "version": version,
        "target": target,
        "lane": lane,
        "binaries": {exe_name: recorded_sha},
        "files": {f"bin/{exe_name}": recorded_sha},
    }
    if include_provenance:
        bundle["provenance"] = {
            "source_closure_sha256": closure,
            "seed_sha256": "b" * 64,
            "fixed_point_pair": "gen3_gen4",
            "host_target": "macos-arm64",
            "host_compiler_sha256": "c" * 64,
        }
    meta_bytes = json.dumps(bundle, indent=2).encode("utf-8")
    prefix = f"xu-v{version}"
    if dest.suffix == ".zip":
        with zipfile.ZipFile(dest, "w") as zf:
            zf.writestr(f"{prefix}/bundle.json", meta_bytes)
            zf.writestr(f"{prefix}/bin/{exe_name}", bin_bytes)
    else:
        with tarfile.open(dest, "w:gz") as tf:
            for name, payload in ((f"{prefix}/bundle.json", meta_bytes), (f"{prefix}/bin/{exe_name}", bin_bytes)):
                ti = tarfile.TarInfo(name)
                ti.size = len(payload)
                tf.addfile(ti, io.BytesIO(payload))
    return bin_bytes, bundle


class PrebuiltXuTests(unittest.TestCase):
    def test_sha256sums_and_complete_target_coverage(self):
        lines = "\n".join(f"{'0' * 64}  {rp.archive_name('v0.16.8', t)}" for t in rp.REQUIRED_TARGETS)
        sums = rp.parse_sha256sums(lines)
        self.assertTrue(rp.has_all_target_archives(sums, "v0.16.8"))
        del sums[rp.archive_name("v0.16.8", "windows-arm64")]
        self.assertFalse(rp.has_all_target_archives(sums, "v0.16.8"))

    def test_extract_verified_tar_and_zip_and_identity(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            tdir = Path(tmpdir)
            for target, ext in (("linux-x64", ".tar.gz"), ("windows-arm64", ".zip")):
                arch = tdir / f"xu-v0.16.8-{target}{ext}"
                bin_bytes, bundle = _build_bundle_archive(arch, target=target)
                extracted, sha, prov = rp.extract_verified_binary(
                    arch,
                    expected_archive_sha256=rp.sha256_file(arch),
                    expected_version="0.16.8",
                    expected_target=target,
                    expected_closure="a" * 64,
                )
                self.assertEqual(extracted, bin_bytes)
                self.assertEqual(sha, rp.sha256_bytes(bin_bytes))
                ident = rp.build_compiler_identity(
                    xu_commit="1" * 40,
                    bench_commit="2" * 40,
                    xu_version="0.16.8",
                    target=target,
                    compiler_sha256=sha,
                    provenance=prov,
                )
                self.assertEqual(
                    set(ident),
                    {
                        "xu_commit",
                        "bench_commit",
                        "xu_version",
                        "target",
                        "compiler_sha256",
                        "source_closure_sha256",
                        "seed_sha256",
                        "fixed_point_pair",
                    },
                )
                self.assertEqual(ident["fixed_point_pair"], bundle["provenance"]["fixed_point_pair"])

    def test_fail_closed_on_missing_or_mismatched_provenance_or_digest(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            tdir = Path(tmpdir)
            no_prov = tdir / "xu-v0.16.8-linux-x64.tar.gz"
            _build_bundle_archive(no_prov, include_provenance=False)
            with self.assertRaisesRegex(ValueError, "missing verified provenance"):
                rp.extract_verified_binary(
                    no_prov,
                    expected_archive_sha256=rp.sha256_file(no_prov),
                    expected_version="0.16.8",
                    expected_target="linux-x64",
                    expected_closure="a" * 64,
                )

            wrong_closure = tdir / "xu-v0.16.8-macos-arm64.tar.gz"
            _build_bundle_archive(wrong_closure, target="macos-arm64", closure="9" * 64)
            with self.assertRaisesRegex(ValueError, "source_closure_sha256 mismatch"):
                rp.extract_verified_binary(
                    wrong_closure,
                    expected_archive_sha256=rp.sha256_file(wrong_closure),
                    expected_version="0.16.8",
                    expected_target="macos-arm64",
                    expected_closure="a" * 64,
                )

            tampered = tdir / "xu-v0.16.8-windows-x64.zip"
            _build_bundle_archive(tampered, target="windows-x64", tamper_binary=True)
            with self.assertRaisesRegex(ValueError, "compiler sha256 mismatch"):
                rp.extract_verified_binary(
                    tampered,
                    expected_archive_sha256=rp.sha256_file(tampered),
                    expected_version="0.16.8",
                    expected_target="windows-x64",
                    expected_closure="a" * 64,
                )


if __name__ == "__main__":
    unittest.main()
