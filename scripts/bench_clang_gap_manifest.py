#!/usr/bin/env python3
"""Validate the frozen 22 micro + 6 Game Xu/Clang comparison manifest and optional Linux PMU attribution."""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / 'tests/bench/clang_gap_manifest.json'
sys.path.insert(0, str(ROOT / 'scripts'))
from bench_crosslang import BY_NAME as MICRO  # noqa: E402
from bench_game import BY_NAME as GAME, QUICK_PERF_N  # noqa: E402
from bench_clang_gap_reference import REFERENCES  # noqa: E402

DEFAULT_PERF_EVENTS = (
    'instructions,cycles,branches,branch-misses,L1-dcache-load-misses,LLC-load-misses'
)


def parse_perf_stat_csv(stderr_text: str) -> dict[str, int | float]:
    """Parse `perf stat -x,` CSV lines and derive IPC and branch-miss percentage."""
    counters: dict[str, int | float] = {}
    for line in stderr_text.splitlines():
        parts = line.split(',')
        if len(parts) < 3:
            continue
        raw_val, _unit, event_name = parts[0].strip(), parts[1].strip(), parts[2].strip()
        if not raw_val or raw_val.startswith('<'):
            continue
        base_event = event_name.split(':', 1)[0]
        try:
            counters[base_event] = int(raw_val)
        except ValueError:
            try:
                counters[base_event] = float(raw_val)
            except ValueError:
                continue
    insns = counters.get('instructions')
    cycles = counters.get('cycles')
    if isinstance(insns, (int, float)) and isinstance(cycles, (int, float)) and cycles > 0:
        counters['ipc'] = round(float(insns) / float(cycles), 4)
    branches = counters.get('branches')
    branch_misses = counters.get('branch-misses')
    if isinstance(branches, (int, float)) and isinstance(branch_misses, (int, float)) and branches > 0:
        counters['branch_miss_pct'] = round(float(branch_misses) * 100.0 / float(branches), 4)
    return counters


def collect_perf_stat(
    argv: list[str],
    *,
    cwd: Path | None = None,
    events: str = DEFAULT_PERF_EVENTS,
    timeout: int = 120,
) -> dict[str, int | float] | None:
    """Run an optional untimed Linux `perf stat -x,` pass and return hardware PMU counters."""
    perf_bin = shutil.which('perf')
    if not sys.platform.startswith('linux') or not perf_bin:
        return None
    proc = subprocess.run(
        [perf_bin, 'stat', '-x,', '-e', events, '--', *argv],
        cwd=cwd or ROOT,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True,
        timeout=timeout,
        check=False,
    )
    if proc.returncode != 0:
        return None
    parsed = parse_perf_stat_csv(proc.stderr)
    return parsed or None


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def load_manifest() -> list[dict]:
    document = json.loads(MANIFEST.read_text())
    if document.get('schema') != 1:
        raise ValueError('unsupported manifest schema')
    entries = document.get('entries')
    if not isinstance(entries, list) or len(entries) != 28:
        raise ValueError('manifest must contain exactly 28 entries')
    names = [e['name'] for e in entries]
    if len(set(names)) != len(names):
        raise ValueError('duplicate benchmark name')
    manifest_micros = {e['name'] for e in entries if e.get('kind') == 'micro'}
    manifest_games = {e['name'] for e in entries if e.get('kind') == 'game'}
    expected_game = {f'game/{name}' for name in GAME}
    if manifest_games != expected_game:
        raise ValueError(f'game names differ: missing={sorted(expected_game - manifest_games)}, extra={sorted(manifest_games - expected_game)}')
    if not (manifest_micros <= (set(MICRO) | set(REFERENCES))):
        raise ValueError(f'unknown micro names: {sorted(manifest_micros - (set(MICRO) | set(REFERENCES)))}')
    if len(manifest_micros) != 22:
        raise ValueError(f'manifest must contain 22 micro entries, got {len(manifest_micros)}')
    for e in entries:
        name = e['name']
        for field in ('xu_source', 'c_source'):
            path = ROOT / e[field]
            if not path.is_file() or not path.resolve().is_relative_to(ROOT):
                raise ValueError(f'{name}: missing or invalid {field}')
        if e['kind'] == 'micro':
            if e['args']:
                raise ValueError(f'{name}: micro arguments changed')
            if name in REFERENCES:
                if e['golden_origin'] != 'independent-reference':
                    raise ValueError(f'{name}: independent reference origin missing')
                actual = (ROOT / f'tests/bench/golden/{name}.txt').read_bytes()
                if actual != REFERENCES[name]().encode():
                    raise ValueError(f'{name}: independent reference changed')
            else:
                if e['golden_origin'] != 'bench_crosslang-locked':
                    raise ValueError(f'{name}: locked golden origin changed')
                actual = MICRO[name].expect.encode()
            if digest(actual) != e['golden_sha256']:
                raise ValueError(f'{name}: micro golden hash mismatch')
        else:
            short = name.split('/', 1)[1]
            game = GAME[short]
            if e['args'] != [str(QUICK_PERF_N[short])] or e['verify_args'] != [str(game.verify_n)]:
                raise ValueError(f'{name}: Game input changed')
            golden = ROOT / e['verify_golden']
            if golden != ROOT / 'tests/bench/game/golden' / game.golden:
                raise ValueError(f'{name}: Game golden path changed')
            if digest(golden.read_bytes()) != e['verify_golden_sha256']:
                raise ValueError(f'{name}: Game golden hash mismatch')
    return entries


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        '--perf-stat',
        nargs=argparse.REMAINDER,
        help='Optional Linux perf stat PMU sampling command: --perf-stat <binary> [args...]',
    )
    ap.add_argument('--perf-events', default=DEFAULT_PERF_EVENTS)
    args = ap.parse_args(argv)
    try:
        entries = load_manifest()
    except (ValueError, KeyError, FileNotFoundError, TypeError) as exc:
        raise SystemExit(f'clang-gap manifest: FAIL: {exc}')
    print(f'clang-gap manifest: PASS ({len(entries)} entries; 22 micro, 6 Game)')
    if args.perf_stat:
        pmu = collect_perf_stat(args.perf_stat, events=args.perf_events)
        print(json.dumps({'pmu': pmu}, ensure_ascii=False))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
