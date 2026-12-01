"""Independent goldens and registry checks for stdlib regexp cross-language benchmarks."""
from __future__ import annotations

import ast
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import bench_crosslang as suite  # noqa: E402
import format_summary as summary  # noqa: E402

GOLDEN = ROOT / "tests" / "bench" / "golden"

REGEXP_BENCHES = ("regexp_log_ops", "regexp_search_cap")


class TestRegexpCrosslangBenchmarks(unittest.TestCase):
    def test_registry_files_and_descriptions(self) -> None:
        source = (ROOT / "scripts" / "bench_crosslang.py").read_text(encoding="utf-8")
        tree = ast.parse(source)
        benches_node = None
        for node in tree.body:
            if isinstance(node, ast.AnnAssign) and getattr(node.target, "id", None) == "BENCHES":
                benches_node = node.value
                break
        self.assertIsNotNone(benches_node)
        ast_names = [elt.args[0].value for elt in benches_node.elts]
        self.assertGreaterEqual(len(ast_names), 123)
        self.assertEqual(len(set(ast_names)), len(ast_names))

        expected_langs = suite.CORE if sys.platform == "darwin" else ("go", "c", "rs")
        self.assertEqual(suite.STDLIB_REGEX, expected_langs)

        cargo_dir = ROOT / "tests" / "bench" / "cross" / "cargo_regex"
        self.assertTrue((cargo_dir / "Cargo.toml").is_file())
        self.assertTrue((cargo_dir / "Cargo.lock").is_file())

        for name in REGEXP_BENCHES:
            self.assertIn(name, suite.BY_NAME)
            self.assertEqual(suite.BY_NAME[name].langs, expected_langs)
            self.assertEqual(suite.SHARD_WEIGHTS.get(name), 2)
            self.assertEqual(summary.BENCH_DESCRIPTIONS[name][2], "string")
            golden_bytes = (GOLDEN / f"{name}.txt").read_bytes()
            self.assertNotIn(b"\r", golden_bytes)
            self.assertEqual(golden_bytes.decode("ascii"), suite.BY_NAME[name].expect)
            self.assertTrue((ROOT / "tests" / "bench" / f"{name}.xu").is_file())
            for ext in ("go", "c", "rs", "swift"):
                self.assertTrue((ROOT / "tests" / "bench" / "cross" / f"{name}.{ext}").is_file())

    def test_regexp_log_ops_oracle(self) -> None:
        text = "".join(
            f"node_id={i + 100}, region=us_east_{(i % 9) + 1}; "
            f"ver={(i % 9) + 1}.{(i * 7 + 3) % 99} | tags=alpha,beta,gamma\n"
            for i in range(36)
        )
        re_kv = re.compile(r"[a-zA-Z_][a-zA-Z0-9_]*=[0-9]+")
        re_sep = re.compile(r"[,;| \n]+")
        re_ver = re.compile(r"([0-9]+)\.([0-9]+)")

        matches = re_kv.findall(text)
        parts = re_sep.split(text)
        r1 = re_ver.sub(r"v\1:\2", text)
        r2 = re_kv.sub("KEY=0", r1)

        per_iter_count = len(matches) + len(parts)
        per_iter_chk = (
            len(matches)
            + len(matches[0])
            + len(matches[-1])
            + len(parts)
            + len(parts[0])
            + len(r1)
            + len(r2)
            + ord(r2[0])
            + ord(r2[-1])
        )
        expected = f"{1200 * per_iter_count}\n{1200 * per_iter_chk}\n"
        self.assertEqual(expected, suite.BY_NAME["regexp_log_ops"].expect)

    def test_regexp_search_cap_oracle(self) -> None:
        methods = ("GET", "POST", "PUT", "DELETE")
        rows_b = []
        for i in range(1800):
            r9 = i % 9
            if i % 90 == 15:
                rows_b.append(
                    f"2026-12-01T12:00:{i % 60:02d}Z WARN worker={i} "
                    f"msg=ERROR_TIMEOUT elapsed=5000ms status=504\n"
                )
            elif i % 18 == 3:
                rows_b.append(
                    f"2026-12-01T12:00:{i % 60:02d}Z ERR worker={i} "
                    f"code=ERROR_CONN:{1000 + i} host=srv{i % 7}\n"
                )
            elif r9 in (1, 2, 4, 7):
                rows_b.append(
                    f"2026-12-01T12:00:{i % 60:02d}Z INFO method={methods[i % 4]} "
                    f"path=/api/v1/items/{i} ok latency=12ms\n"
                )
            else:
                rows_b.append(
                    f"2026-12-01T12:00:{i % 60:02d}Z DBG heartbeat tick={i} "
                    f"pool=default queue_depth={i % 16}\n"
                )
        text_b = "".join(rows_b)

        rows_c = [
            f"TS=2026-12-{(i % 28) + 1:02d} {i % 24:02d}:{(i * 3) % 60:02d}:{(i * 7) % 60:02d} "
            f"TOK=abcdefgh{1000 + i} ID={i % 97}\n"
            for i in range(200)
        ] + [
            f"PAD_ROW_{i:04d} CPU={i % 100}% MEM={128 + (i % 512)}MB OK\n"
            for i in range(400)
        ]
        text_c = "".join(rows_c)

        text_d = (
            "log: foo_ERROR item=12 bar_error MIX_Error; "
            "中文测试正则表达式 性能基准与正确性验证;\n"
        ) * 65

        match_count = 0
        byte_sum = 0

        for iters, pat, src in (
            (150, re.compile(r"ERROR_TIMEOUT"), text_b),
            (150, re.compile(r"ERROR_[A-Z]+:[0-9]+"), text_b),
            (80, re.compile(r"GET|POST|PUT|DELETE"), text_b),
        ):
            hits = [len(m.group(0).encode("utf-8")) for m in pat.finditer(src)]
            match_count += iters * len(hits)
            byte_sum += iters * sum(hits)

        for pat_s in (
            r"([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2})",
            r"([a-z]+)([a-z]+[0-9]+)",
        ):
            pat = re.compile(pat_s)
            cnt = 0
            bsum = 0
            for m in pat.finditer(text_c):
                cnt += 1
                bsum += sum(len(g.encode("utf-8")) for g in (m.group(0), *m.groups()) if g is not None)
            match_count += 80 * cnt
            byte_sum += 80 * bsum

        han_runs = [m.group(0) for m in re.compile(r"[\u4e00-\u9fff]+").finditer(text_d)]
        match_count += 80 * len(han_runs)
        byte_sum += 80 * sum(len(s.encode("utf-8")) for s in han_runs)

        err_runs = [m.group(0) for m in re.compile(r"(?i)[a-z]+_error").finditer(text_d)]
        match_count += 80 * len(err_runs)
        byte_sum += 80 * sum(len(s.encode("utf-8")) for s in err_runs)

        expected = f"{match_count}\n{byte_sum}\n"
        self.assertEqual(expected, suite.BY_NAME["regexp_search_cap"].expect)


if __name__ == "__main__":
    unittest.main()
