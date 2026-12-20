"""Tests for cross-run Xu/native ratio regression comparator."""
from __future__ import annotations

import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import compare_runs  # noqa: E402


def _write_run(root: Path, plat_rows: dict[str, list[dict]]) -> Path:
    for pid, benches in plat_rows.items():
        rdir = root / f"benchmark-reports-{pid}"
        rdir.mkdir(parents=True, exist_ok=True)
        payload = {"metadata": {"platform_id": pid}, "benches": benches}
        (rdir / f"benchmarks-{pid}.json").write_text(json.dumps(payload), encoding="utf-8")
    return root


def test_compare_runs_flags_multi_platform_regression_and_uses_shared_peers(tmp_path: Path):
    old_dir = _write_run(
        tmp_path / "old",
        {
            "linux-x64": [
                {"name": "loop_x", "category": "control", "xu_wall_ms": 10.0, "c_wall_ms": 10.0},
                {"name": "single_plat_jitter", "category": "algo", "xu_wall_ms": 10.0, "c_wall_ms": 10.0},
                {"name": "new_rust_only", "category": "algo", "xu_wall_ms": 10.0, "c_wall_ms": 10.0},
            ],
            "linux-arm64": [
                {"name": "loop_x", "category": "control", "xu_wall_ms": 10.0, "c_wall_ms": 10.0},
                {"name": "single_plat_jitter", "category": "algo", "xu_wall_ms": 10.0, "c_wall_ms": 10.0},
                {"name": "new_rust_only", "category": "algo", "xu_wall_ms": 10.0, "c_wall_ms": 10.0},
            ],
        },
    )
    new_dir = _write_run(
        tmp_path / "new",
        {
            "linux-x64": [
                {"name": "loop_x", "category": "control", "xu_wall_ms": 13.0, "c_wall_ms": 10.0},
                {"name": "single_plat_jitter", "category": "algo", "xu_wall_ms": 15.0, "c_wall_ms": 10.0},
                # rust was added in new_dir only; must still compare against shared C peer (10.0)
                {"name": "new_rust_only", "category": "algo", "xu_wall_ms": 10.0, "c_wall_ms": 10.0, "rust_wall_ms": 5.0},
            ],
            "linux-arm64": [
                {"name": "loop_x", "category": "control", "xu_wall_ms": 12.5, "c_wall_ms": 10.0},
                {"name": "single_plat_jitter", "category": "algo", "xu_wall_ms": 10.5, "c_wall_ms": 10.0},
                {"name": "new_rust_only", "category": "algo", "xu_wall_ms": 10.0, "c_wall_ms": 10.0, "rust_wall_ms": 5.0},
            ],
        },
    )

    shared, regs = compare_runs.compare_run_dirs(old_dir, new_dir, threshold=0.15, min_platforms=2)
    assert shared == ["linux-arm64", "linux-x64"]
    assert [r.bench for r in regs] == ["loop_x"]
    assert len(regs[0].platforms) == 2

    rc_fail = compare_runs.main(["--old", str(old_dir), "--new", str(new_dir), "--fail"])
    assert rc_fail == 1

    rc_excluded = compare_runs.main(
        ["--old", str(old_dir), "--new", str(new_dir), "--exclude", "loop_x", "--fail"]
    )
    assert rc_excluded == 0


def test_compare_runs_includes_cpp_wall_ms_in_native_keys(tmp_path: Path):
    assert "cpp_wall_ms" in compare_runs.NATIVE_KEYS
    old_dir = _write_run(
        tmp_path / "old_cpp",
        {
            "linux-x64": [{"name": "cpp_only", "category": "algo", "xu_wall_ms": 10.0, "cpp_wall_ms": 10.0}],
            "linux-arm64": [{"name": "cpp_only", "category": "algo", "xu_wall_ms": 10.0, "cpp_wall_ms": 10.0}],
        },
    )
    new_dir = _write_run(
        tmp_path / "new_cpp",
        {
            "linux-x64": [{"name": "cpp_only", "category": "algo", "xu_wall_ms": 12.5, "cpp_wall_ms": 10.0}],
            "linux-arm64": [{"name": "cpp_only", "category": "algo", "xu_wall_ms": 12.5, "cpp_wall_ms": 10.0}],
        },
    )
    _shared, regs = compare_runs.compare_run_dirs(old_dir, new_dir, threshold=0.15, min_platforms=2)
    assert [r.bench for r in regs] == ["cpp_only"]
