"""Registry, toolchain, and smoke execution checks for C++20 peer benchmarks."""
from __future__ import annotations

from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import bench_crosslang as suite  # noqa: E402
import format_summary as summary  # noqa: E402


class TestCppPeerSuite(unittest.TestCase):
    def test_every_registered_bench_has_cpp_peer_and_source(self) -> None:
        self.assertEqual(len(suite.BENCHES), 161)
        for bench in suite.BENCHES:
            self.assertIn("cpp", bench.langs, f"{bench.name} missing 'cpp' in langs")
            src = suite.cross_src(bench.name, "cpp")
            self.assertTrue(src.is_file(), f"missing C++ source: {src}")
        self.assertTrue((suite.CROSS / "aes_software.hpp").is_file())

    def test_cxx_compile_argv_and_toolchain_parsing(self) -> None:
        with patch.object(suite.sys, "platform", "linux"):
            argv = suite.cxx_compile_argv("clang++", suite.cross_src("loop_sum", "cpp"), ["-O2"], Path("/tmp/out"))
            self.assertEqual(argv[:4], ["clang++", "-std=c++20", "-O2", "-o"])
            self.assertIn("-lm", argv)
            self.assertIn("-pthread", argv)
            self.assertNotIn("-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH", argv)

        with patch.object(suite.sys, "platform", "win32"):
            argv_http = suite.cxx_compile_argv(
                "clang++", suite.cross_src("http_concurrent", "cpp"), ["-O2"], Path("out.exe")
            )
            self.assertIn("-lws2_32", argv_http)
            self.assertIn("-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH", argv_http)
            argv_plain = suite.cxx_compile_argv(
                "clang++", suite.cross_src("loop_sum", "cpp"), ["-O2"], Path("out.exe")
            )
            self.assertNotIn("-lws2_32", argv_plain)
            self.assertIn("-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH", argv_plain)

        toolchains = summary.parse_toolchains(
            "# clang: Ubuntu clang 21.1.0\n"
            "# clang++: Ubuntu clang++ 21.1.0\n"
            "# rustc: rustc 1.100.0\n"
            "# go: go version go1.27.4 linux/amd64\n"
        )
        self.assertEqual(toolchains["clang++"], "Ubuntu clang++ 21.1.0")

    @unittest.skipUnless(shutil.which("clang++"), "clang++ unavailable")
    def test_cpp_smoke_subset_compiles_and_matches_golden(self) -> None:
        smoke = (
            "startup",
            "fib",
            "loop_sum",
            "method_sum",
            "map_ops",
            "sort_lcg",
            "iface_sum",
            "math_bits",
            "aes128_key_setup",
            "chan_ping",
            "skynet",
            "http_concurrent",
        )
        with tempfile.TemporaryDirectory(prefix="xu-cpp-smoke-") as td:
            td_path = Path(td)
            for name in smoke:
                with self.subTest(bench=name):
                    out = td_path / name
                    cmd = suite.cxx_compile_argv("clang++", suite.cross_src(name, "cpp"), ["-O2"], out)
                    self.assertIsNotNone(cmd)
                    built = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
                    self.assertEqual(built.returncode, 0, built.stderr)
                    ran = subprocess.run([str(out)], capture_output=True, text=True, cwd=td_path, timeout=30)
                    self.assertEqual(ran.returncode, 0, ran.stderr)
                    self.assertEqual(ran.stdout, suite.BY_NAME[name].expect)


if __name__ == "__main__":
    unittest.main()
