#!/usr/bin/env python3
"""Compare two downloaded CI benchmark run directories for Xu ratio regressions."""
from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
from pathlib import Path
import re
import sys

NATIVE_KEYS = ("c_wall_ms", "cpp_wall_ms", "rust_wall_ms")
REPORT_PATTERN = re.compile(r"^benchmark-reports-([a-z0-9_-]+)$")


@dataclass(frozen=True)
class PlatformComparison:
    platform: str
    ratio_old: float
    ratio_new: float
    regression_factor: float


@dataclass(frozen=True)
class WorkloadRegression:
    bench: str
    category: str
    platforms: list[PlatformComparison]

    @property
    def max_factor(self) -> float:
        return max(p.regression_factor for p in self.platforms)


def load_run_platforms(run_dir: Path) -> dict[str, dict]:
    """Load `benchmark-reports-<plat>/benchmarks-<plat>.json` payloads from a run dir."""
    if not run_dir.is_dir():
        raise FileNotFoundError(f"Run directory not found: {run_dir}")
    platforms: dict[str, dict] = {}
    for entry in sorted(run_dir.iterdir()):
        if not entry.is_dir():
            continue
        m = REPORT_PATTERN.match(entry.name)
        if not m:
            continue
        pid = m.group(1)
        json_path = entry / f"benchmarks-{pid}.json"
        if not json_path.is_file():
            continue
        platforms[pid] = json.loads(json_path.read_text(encoding="utf-8"))
    if not platforms:
        raise ValueError(f"No benchmark-reports-<plat>/benchmarks-<plat>.json found in {run_dir}")
    return platforms


def compare_run_dirs(
    old_dir: Path,
    new_dir: Path,
    *,
    threshold: float = 0.15,
    min_platforms: int = 2,
    exclude: set[str] | None = None,
) -> tuple[list[str], list[WorkloadRegression]]:
    """Return shared platforms and flagged regressions sorted by severity."""
    old_plats = load_run_platforms(old_dir)
    new_plats = load_run_platforms(new_dir)
    shared_plats = sorted(set(old_plats) & set(new_plats))
    excluded = exclude or set()

    old_by_plat = {
        pid: {b["name"]: b for b in old_plats[pid].get("benches", []) if b.get("name")}
        for pid in shared_plats
    }
    new_by_plat = {
        pid: {b["name"]: b for b in new_plats[pid].get("benches", []) if b.get("name")}
        for pid in shared_plats
    }

    all_benches: list[str] = []
    seen_benches: set[str] = set()
    categories: dict[str, str] = {}
    for pid in shared_plats:
        for name, item in new_by_plat[pid].items():
            if name not in seen_benches:
                seen_benches.add(name)
                all_benches.append(name)
            if name not in categories and item.get("category"):
                categories[name] = str(item["category"])

    regressions: list[WorkloadRegression] = []
    cutoff = 1.0 + threshold
    for bench in all_benches:
        if bench in excluded:
            continue
        flagged: list[PlatformComparison] = []
        for pid in shared_plats:
            old_b = old_by_plat[pid].get(bench)
            new_b = new_by_plat[pid].get(bench)
            if not old_b or not new_b:
                continue
            xu_old = old_b.get("xu_wall_ms")
            xu_new = new_b.get("xu_wall_ms")
            if not xu_old or not xu_new or xu_old <= 0 or xu_new <= 0:
                continue
            shared_peers = [
                k for k in NATIVE_KEYS
                if (old_b.get(k) or 0) > 0 and (new_b.get(k) or 0) > 0
            ]
            if not shared_peers:
                continue
            best_old = min(float(old_b[k]) for k in shared_peers)
            best_new = min(float(new_b[k]) for k in shared_peers)
            ratio_old = float(xu_old) / best_old
            ratio_new = float(xu_new) / best_new
            factor = ratio_new / ratio_old
            if factor > cutoff:
                flagged.append(
                    PlatformComparison(
                        platform=pid,
                        ratio_old=ratio_old,
                        ratio_new=ratio_new,
                        regression_factor=factor,
                    )
                )
        if len(flagged) >= min_platforms:
            regressions.append(
                WorkloadRegression(
                    bench=bench,
                    category=categories.get(bench, ""),
                    platforms=flagged,
                )
            )

    regressions.sort(key=lambda r: (-len(r.platforms), -r.max_factor, r.bench))
    return shared_plats, regressions


def format_markdown_report(
    shared_plats: list[str],
    regressions: list[WorkloadRegression],
    *,
    threshold: float,
    min_platforms: int,
) -> str:
    lines = [
        "### Cross-Run Xu/Native Regression Comparison",
        "",
        f"- **Shared platforms ({len(shared_plats)})**: {', '.join(f'`{p}`' for p in shared_plats)}",
        f"- **Rule**: `(xu_new / best_native_new) / (xu_old / best_native_old) > {1.0 + threshold:.2f}` on at least `{min_platforms}` platform(s)",
        "",
    ]
    if not regressions:
        lines.append("No cross-run regressions detected.")
        return "\n".join(lines)

    lines.append("| Workload | Category | Flagged | Max factor | Platform details (old -> new, factor) |")
    lines.append("|---|---|---:|---:|---|")
    for reg in regressions:
        details = ", ".join(
            f"`{p.platform}`: {p.ratio_old:.2f}x -> {p.ratio_new:.2f}x (**{p.regression_factor:.2f}x**)"
            for p in reg.platforms
        )
        lines.append(
            f"| `{reg.bench}` | {reg.category or '-'} | {len(reg.platforms)}/{len(shared_plats)} | "
            f"{reg.max_factor:.2f}x | {details} |"
        )
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--old", required=True, type=Path, help="Old downloaded CI run directory")
    ap.add_argument("--new", required=True, type=Path, help="New downloaded CI run directory")
    ap.add_argument("--threshold", type=float, default=0.15, help="Relative regression threshold (default: 0.15)")
    ap.add_argument("--min-platforms", type=int, default=2, help="Minimum flagged platforms (default: 2)")
    ap.add_argument("--exclude", default="", help="Comma-separated workload names to exclude")
    ap.add_argument("--fail", action="store_true", help="Exit 1 if any regression is flagged")
    args = ap.parse_args(argv)

    exclude = {item.strip() for item in args.exclude.split(",") if item.strip()}
    shared_plats, regressions = compare_run_dirs(
        args.old,
        args.new,
        threshold=args.threshold,
        min_platforms=args.min_platforms,
        exclude=exclude,
    )
    print(
        format_markdown_report(
            shared_plats,
            regressions,
            threshold=args.threshold,
            min_platforms=args.min_platforms,
        )
    )
    if args.fail and regressions:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
