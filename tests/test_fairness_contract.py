"""Fairness contracts for AES dual-track symmetry, microbenchmark anti-folding, and cohort reporting."""
from __future__ import annotations

import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import format_summary as summary  # noqa: E402


class FairnessContractTests(unittest.TestCase):
    def test_crosslang_aes_uses_pure_software_kernel_not_hw_stdlib(self) -> None:
        for bits in (128, 192, 256):
            for op in ("encrypt", "decrypt", "key_setup"):
                src = (ROOT / "tests" / "bench" / f"aes{bits}_{op}.xu").read_text(encoding="utf-8")
                code_only = "\n".join(line for line in src.splitlines() if not line.strip().startswith("//"))
                self.assertNotIn("#crypto/aes", code_only, f"aes{bits}_{op}.xu must stay pure-software")
                self.assertIn("fn encrypt(", code_only)
                self.assertIn("fn decrypt(", code_only)
                self.assertIn("fn expand_key(", code_only)

    def test_stdlib_hw_aes_bench_exists_and_uses_crypto_aes(self) -> None:
        hw_path = ROOT / "tests" / "bench" / "stdlib" / "crypto_aes_hw.xu"
        self.assertTrue(hw_path.is_file())
        text = hw_path.read_text(encoding="utf-8")
        code_only = "\n".join(line for line in text.splitlines() if not line.strip().startswith("//"))
        self.assertIn("#crypto/aes", code_only)
        self.assertNotIn("hw_accel", code_only)

    def test_microbenchmarks_have_symmetric_runtime_anti_folding_guards(self) -> None:
        for name in ("fib", "loop_sum", "method_sum"):
            xu_text = (ROOT / "tests" / "bench" / f"{name}.xu").read_text(encoding="utf-8")
            self.assertIn("args().len", xu_text, name)
            c_text = (ROOT / "tests" / "bench" / "cross" / f"{name}.c").read_text(encoding="utf-8")
            self.assertIn("argc", c_text, name)
            cpp_text = (ROOT / "tests" / "bench" / "cross" / f"{name}.cpp").read_text(encoding="utf-8")
            self.assertIn("argc", cpp_text, name)
            rs_text = (ROOT / "tests" / "bench" / "cross" / f"{name}.rs").read_text(encoding="utf-8")
            self.assertIn("std::env::args().len()", rs_text, name)
            go_text = (ROOT / "tests" / "bench" / "cross" / f"{name}.go").read_text(encoding="utf-8")
            self.assertIn("os.Args", go_text, name)
        fib_xu = (ROOT / "tests" / "bench" / "fib.xu").read_text(encoding="utf-8")
        self.assertIn("if n == 0", fib_xu)
        self.assertIn("if n == 1", fib_xu)

    def test_fib_description_matches_fib34_input(self) -> None:
        zh, en, cat = summary.BENCH_DESCRIPTIONS["fib"]
        self.assertIn("fib 34", zh)
        self.assertIn("fib 34", en)
        self.assertNotIn("35", zh)
        self.assertNotIn("35", en)
        self.assertEqual(cat, "control")

    def test_payload_and_markdown_separate_cohorts_and_concurrency_models(self) -> None:
        records = [
            {"bench": "matmul", "impl": "Xu", "status": "ok", "wall_ms": 10.0, "best_ms": 9.8, "rss_mib": 2.0, "cpu_ms": 9.5, "bytes": 40000},
            {"bench": "matmul", "impl": "clang -O3", "status": "ok", "wall_ms": 10.0, "best_ms": 9.8, "rss_mib": 2.0, "cpu_ms": 9.5, "bytes": 35000},
            {"bench": "matmul", "impl": "clang++ -O3", "status": "ok", "wall_ms": 8.0, "best_ms": 7.9, "rss_mib": 2.1, "cpu_ms": 7.8, "bytes": 36000},
            {"bench": "aes128_encrypt", "impl": "Xu", "status": "ok", "wall_ms": 30.0, "best_ms": 29.0, "rss_mib": 1.6, "cpu_ms": 29.0, "bytes": 49000},
            {"bench": "aes128_encrypt", "impl": "clang -O3", "status": "ok", "wall_ms": 15.0, "best_ms": 14.5, "rss_mib": 1.7, "cpu_ms": 14.5, "bytes": 34000},
            {"bench": "aes128_encrypt", "impl": "clang++ -O3", "status": "ok", "wall_ms": 15.0, "best_ms": 14.5, "rss_mib": 1.7, "cpu_ms": 14.5, "bytes": 34000},
            {"bench": "fib", "impl": "Xu", "status": "ok", "wall_ms": 20.0, "best_ms": 19.0, "rss_mib": 1.6, "cpu_ms": 19.0, "bytes": 33000},
            {"bench": "fib", "impl": "clang -O3", "status": "ok", "wall_ms": 10.0, "best_ms": 9.5, "rss_mib": 1.6, "cpu_ms": 9.5, "bytes": 33000},
            {"bench": "thread_ring", "impl": "Xu", "status": "ok", "wall_ms": 15.0, "best_ms": 14.0, "rss_mib": 2.0, "cpu_ms": 14.0, "bytes": 50000},
            {"bench": "thread_ring", "impl": "go build", "status": "ok", "wall_ms": 15.0, "best_ms": 14.0, "rss_mib": 8.0, "cpu_ms": 14.0, "bytes": 2400000},
            {"bench": "thread_ring", "impl": "clang++ -O3", "status": "ok", "wall_ms": 450.0, "best_ms": 440.0, "rss_mib": 10.0, "cpu_ms": 440.0, "bytes": 380000},
            {"bench": "thread_ring", "impl": "rustc -O3", "status": "ok", "wall_ms": 600.0, "best_ms": 590.0, "rss_mib": 12.0, "cpu_ms": 590.0, "bytes": 450000},
        ]
        names = ["matmul", "aes128_encrypt", "fib", "thread_ring"]
        raw = "# benches: " + ", ".join(names) + "\n" + "\n".join("# result: " + json.dumps(r) for r in records)
        payload = summary.build_benchmark_payload(summary.parse_crosslang_txt(raw), {"xu_version": "0.18.3"})
        meta = payload["metadata"]
        self.assertEqual(meta["suite_fairness_version"], 2)
        self.assertEqual(meta["summary"]["core_single_thread"]["count"], 2)
        self.assertEqual(meta["summary"]["full_suite"]["count"], 4)
        self.assertEqual(meta["summary"]["concurrency_same_model"]["peers"]["go"]["geomean"], 1.0)
        self.assertEqual(meta["summary"]["concurrency_cross_model"]["peers"]["rust"]["geomean"], 0.03)
        self.assertEqual(meta["summary"]["core_single_thread"]["peers"]["cpp"]["compared"], 2)
        by_name = {b["name"]: b for b in payload["benches"]}
        self.assertEqual(by_name["matmul"]["cohort"], "core")
        self.assertEqual(by_name["matmul"]["cpp_wall_ms"], 8.0)
        self.assertEqual(by_name["matmul"]["ratio_vs_cpp"], 1.25)
        self.assertEqual(by_name["aes128_encrypt"]["cohort"], "core")
        self.assertEqual(by_name["aes128_encrypt"]["aes_mode"], "symmetric_software")
        self.assertEqual(by_name["fib"]["cohort"], "micro")
        self.assertEqual(by_name["thread_ring"]["cohort"], "concurrency")
        self.assertEqual(by_name["thread_ring"]["concurrency_models"]["same_model_peers"], ["go"])
        self.assertIn("cpp", by_name["thread_ring"]["concurrency_models"]["cross_model_peers"])
        md = summary.generate_markdown_summary(payload)
        self.assertIn("统计口径汇总", md)
        self.assertIn("单线程同构核心", md)
        self.assertIn("vs C++ 最佳", md)


if __name__ == "__main__":
    unittest.main()
