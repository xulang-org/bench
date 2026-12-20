#!/usr/bin/env python3
"""Build a single Cargo binary peer into an explicit output path."""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys


def resolve_cargo(rustc_bin: str | None) -> str:
    if rustc_bin:
        sibling = Path(rustc_bin).parent / ("cargo.exe" if sys.platform == "win32" else "cargo")
        if sibling.is_file():
            return str(sibling)
    found = shutil.which("cargo")
    if not found:
        raise SystemExit("cargo not found")
    return found


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", required=True)
    ap.add_argument("--target-dir", required=True)
    ap.add_argument("--profile", required=True, choices=("o0", "o1", "o2", "o3"))
    ap.add_argument("--bin", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--rustc-bin", default=None)
    args = ap.parse_args()

    cargo_bin = resolve_cargo(args.rustc_bin)
    target_dir = Path(args.target_dir)
    profile_dir = target_dir / args.profile
    ext = ".exe" if sys.platform == "win32" else ""
    built_bin = profile_dir / f"{args.bin}{ext}"

    # Remove the final binary executable so Cargo re-runs the binary link step
    # during compile-time benchmarks without invalidating compiled crates.
    if built_bin.exists():
        built_bin.unlink()

    env = os.environ.copy()
    if args.rustc_bin:
        env["RUSTC"] = args.rustc_bin

    cmd = [
        cargo_bin,
        "build",
        "--locked",
        "--manifest-path",
        args.manifest,
        "--target-dir",
        str(target_dir),
        "--profile",
        args.profile,
        "--bin",
        args.bin,
    ]
    res = subprocess.run(cmd, env=env, capture_output=True, text=True)
    if res.returncode != 0 or not built_bin.is_file():
        sys.stderr.write(res.stderr or res.stdout or "cargo build failed\n")
        return res.returncode or 1

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(built_bin, out_path)
    if sys.platform != "win32":
        out_path.chmod(out_path.stat().st_mode | 0o111)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
