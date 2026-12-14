"""Tests for --adaptive-max-iters sampling in bench_crosslang.timed_runs."""
from __future__ import annotations

from pathlib import Path
import sys
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import bench_crosslang as suite  # noqa: E402


def _fake_runner(walls_s: list[float]):
    calls = 0

    def _run_one(*_a, **_kw):
        nonlocal calls
        w = walls_s[min(calls, len(walls_s) - 1)]
        calls += 1
        return SimpleNamespace(
            wall_s=w,
            max_rss_mib=1.0,
            cpu_s=w * 0.9,
            stdout=b"ok\n",
            stderr=b"",
            returncode=0,
            rss_curve=(),
        )

    return _run_one, lambda: calls


def test_adaptive_disabled_by_default(monkeypatch):
    fn, count = _fake_runner([0.001, 0.002, 0.003])
    monkeypatch.setattr(suite, "run_one", fn)
    st = suite.timed_runs("prog", 3, adaptive_max_iters=0)
    assert count() == 3
    assert st.iters == 3


def test_adaptive_triggers_on_noisy_run(monkeypatch):
    # Initial 3 samples: best=0.010, median=0.020 => 2.0 > 1.15 -> extends to 6
    fn, count = _fake_runner([0.010, 0.020, 0.030, 0.011, 0.012, 0.013])
    monkeypatch.setattr(suite, "run_one", fn)
    st = suite.timed_runs("prog", 3, adaptive_max_iters=6)
    assert count() == 6
    assert st.iters == 6


def test_adaptive_triggers_on_short_run(monkeypatch):
    # Stable but < 5 ms (0.002s) -> extends to 5
    fn, count = _fake_runner([0.002] * 5)
    monkeypatch.setattr(suite, "run_one", fn)
    st = suite.timed_runs("prog", 3, adaptive_max_iters=5)
    assert count() == 5
    assert st.iters == 5


def test_adaptive_does_not_extend_stable_normal_run(monkeypatch):
    # Stable (>= 5ms, median/best <= 1.15) -> stops at initial 3
    fn, count = _fake_runner([0.020, 0.021, 0.022, 0.020, 0.020])
    monkeypatch.setattr(suite, "run_one", fn)
    st = suite.timed_runs("prog", 3, adaptive_max_iters=6)
    assert count() == 3
    assert st.iters == 3
