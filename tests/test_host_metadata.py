"""Tests for runner host metadata collection and shard summary preservation."""
from __future__ import annotations

import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import bench_crosslang as suite  # noqa: E402
import format_summary as summary  # noqa: E402


def test_collect_host_metadata_has_required_fields():
    info = suite.collect_host_metadata()
    assert set(info.keys()) == {"cpu_model", "logical_cpus", "machine", "os_release"}
    assert isinstance(info["cpu_model"], str) and info["cpu_model"]
    assert isinstance(info["logical_cpus"], int) and info["logical_cpus"] >= 0
    assert isinstance(info["machine"], str) and info["machine"]
    assert isinstance(info["os_release"], str) and info["os_release"]


def test_collect_host_metadata_fallbacks_to_unknown_on_probe_failure(monkeypatch):
    monkeypatch.setattr(suite.sys, "platform", "darwin")
    monkeypatch.setattr(
        suite.subprocess,
        "check_output",
        lambda *a, **kw: (_ for _ in ()).throw(RuntimeError("boom")),
    )
    info = suite.collect_host_metadata()
    assert info["cpu_model"] == "unknown"


def test_build_benchmark_payload_preserves_host_only_when_present():
    parsed = {
        "startup": {
            "Xu": {"status": "ok", "wall_ms": 0.2, "best_ms": 0.18, "rss_mib": 0.02, "cpu_ms": 0.1, "bytes": 7408},
        }
    }
    without_host = summary.build_benchmark_payload(parsed, {"xu_version": "0.18.5", "toolchains": {}})
    assert "host" not in without_host["metadata"]
    assert "hosts" not in without_host["metadata"]

    host_obj = {"cpu_model": "Apple M3 Max", "logical_cpus": 16, "machine": "arm64", "os_release": "24.0.0"}
    with_host = summary.build_benchmark_payload(parsed, {"xu_version": "0.18.5", "toolchains": {}, "host": host_obj})
    assert with_host["metadata"]["host"] == host_obj


def test_merge_platform_shards_deduplicates_hosts(tmp_path: Path):
    h1 = {"cpu_model": "AMD EPYC 7763", "logical_cpus": 4, "machine": "x86_64", "os_release": "6.8.0"}
    h2 = {"cpu_model": "AMD EPYC 9R14", "logical_cpus": 4, "machine": "x86_64", "os_release": "6.8.0"}
    identity = {"xu_version": "0.18.5", "target": "linux-x64", "xu_commit": "abc"}

    def write_shard(idx: int, total: int, bench: str, host: dict):
        sdir = tmp_path / f"shard-{idx}"
        sdir.mkdir(parents=True)
        (sdir / "compiler-identity.json").write_text(json.dumps(identity), encoding="utf-8")
        res = {"impl": "Xu", "bench": bench, "status": "ok", "wall_ms": 1.0, "best_ms": 0.9, "rss_mib": 0.1, "cpu_ms": 0.8, "bytes": 8000, "text_bytes": 3000}
        (sdir / "crosslang.txt").write_text(
            "\n".join([
                "# lane: product",
                "# host: Linux x86_64",
                "# rss_method: linux-post-exec-vmhwm-v1",
                f"# host: {json.dumps(host, sort_keys=True)}",
                f"# shard: {idx}/{total}",
                f"# benches: {bench}",
                "# clang: clang 21",
                "",
                "## runtime + resources + binary size",
                "impl                   bench           best_ms   med_ms  rss_mib   cpu_ms      bytes  stdout",
                f"# result: {json.dumps(res)}",
            ]) + "\n",
            encoding="utf-8",
        )
        return sdir

    s1 = write_shard(1, 3, "startup", h1)
    s2 = write_shard(2, 3, "loop_sum", h1)
    s3 = write_shard(3, 3, "fib", h2)
    out = tmp_path / "merged"
    payload = summary.merge_platform_shards(
        [s1, s2, s3],
        out,
        platform_id="linux-x64",
        expected_shard_total=3,
        expected_benches=["startup", "loop_sum", "fib"],
    )
    assert payload["metadata"]["host"] == h1
    assert payload["metadata"]["hosts"] == [h1, h2]
