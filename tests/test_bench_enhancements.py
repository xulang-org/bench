"""Unit tests for Win32 Job Object compile metrics, TIME_WAIT loopback interleaving, .text code-size parsing, and Linux PMU CSV attribution."""
from __future__ import annotations

import math
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import bench_clang_gap_manifest as gap_manifest  # noqa: E402
import bench_crosslang as crosslang  # noqa: E402
import bench_opt_levels as opt_levels  # noqa: E402
import bench_rusage as rusage  # noqa: E402


class TestBenchEnhancements(unittest.TestCase):
    def test_interleave_loopback_benches_spaces_socket_workloads(self) -> None:
        lb1 = crosslang.Bench("lb_one", "ok\n", "net", ("go",), loopback_connections=3200)
        lb2 = crosslang.Bench("lb_two", "ok\n", "net", ("go",), loopback_connections=1600)
        cpu1 = crosslang.Bench("scimark_fft", "ok\n", "cpu", ("go",))
        cpu2 = crosslang.Bench("cdcl_sat_solver", "ok\n", "cpu", ("go",))
        cpu3 = crosslang.Bench("loop_sum", "ok\n", "cpu", ("go",))
        ordered = crosslang.interleave_loopback_benches([lb1, lb2, cpu3, cpu1, cpu2])
        self.assertEqual({b.name for b in ordered}, {"lb_one", "lb_two", "scimark_fft", "cdcl_sat_solver", "loop_sum"})
        idx1 = [b.name for b in ordered].index("lb_one")
        idx2 = [b.name for b in ordered].index("lb_two")
        self.assertGreater(abs(idx2 - idx1), 1, f"Loopback benches stayed adjacent: {[b.name for b in ordered]}")

    def test_binary_text_bytes_macho_elf_pe(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            td_p = Path(td)
            # 1. Synthetic Mach-O 64-bit with 1 LC_SEGMENT_64 containing __TEXT,__text of size 0x4321
            macho_hdr = struct.pack("<IIIIIIII", 0xFEEDFACF, 0x0100000C, 0, 2, 1, 152, 0, 0)
            seg_cmd = struct.pack(
                "<II16sQQQQIIII",
                0x19,
                152,
                b"__TEXT\x00" + b"\x00" * 9,
                0x100000000,
                0x8000,
                0,
                0x8000,
                5,
                5,
                1,
                0,
            )
            sect = struct.pack(
                "<16s16sQQIIIIIIII",
                b"__text\x00" + b"\x00" * 9,
                b"__TEXT\x00" + b"\x00" * 9,
                0x100000400,
                0x4321,
                0x400,
                2,
                0,
                0,
                0x80000400,
                0,
                0,
                0,
            )
            p_macho = td_p / "fake_macho"
            p_macho.write_bytes(macho_hdr + seg_cmd + sect)
            self.assertEqual(crosslang.binary_text_bytes(p_macho), 0x4321)

            # 2. Synthetic ELF64 little-endian with .shstrtab (index 1) and .text (index 2) of size 0x5678
            shstr = b"\x00.shstrtab\x00.text\x00"
            shstr_off = 64
            sh_off = shstr_off + ((len(shstr) + 7) & ~7)
            elf_hdr = (
                b"\x7fELF"
                + bytes([2, 1, 1, 0])
                + b"\x00" * 8
                + struct.pack("<HHIQQQIHHHHHH", 2, 0x3E, 1, 0, 0, sh_off, 0, 64, 0, 0, 64, 3, 1)
            )
            pad = b"\x00" * (sh_off - (64 + len(shstr)))
            sh0 = b"\x00" * 64
            sh1 = struct.pack("<IIQQQQIIQQ", 1, 3, 0, 0, shstr_off, len(shstr), 0, 0, 1, 0)
            sh2 = struct.pack("<IIQQQQIIQQ", 11, 1, 6, 0x401000, 0x1000, 0x5678, 0, 0, 16, 0)
            p_elf = td_p / "fake_elf"
            p_elf.write_bytes(elf_hdr + shstr + pad + sh0 + sh1 + sh2)
            self.assertEqual(crosslang.binary_text_bytes(p_elf), 0x5678)

            # 3. Synthetic PE32+ with .text VirtualSize = 0x3456
            dos = bytearray(0x80)
            dos[0:2] = b"MZ"
            struct.pack_into("<I", dos, 0x3C, 0x80)
            coff = b"PE\x00\x00" + struct.pack("<HHIIIHH", 0x8664, 1, 0, 0, 0, 0, 0)
            pe_sect = struct.pack("<8sIIIIIIHHI", b".text\x00\x00\x00", 0x3456, 0x1000, 0x3600, 0x400, 0, 0, 0, 0, 0x60000020)
            p_pe = td_p / "fake_pe.exe"
            p_pe.write_bytes(bytes(dos) + coff + pe_sect)
            self.assertEqual(crosslang.binary_text_bytes(p_pe), 0x3456)

    def test_parse_perf_stat_csv_derives_ipc_and_branch_miss_pct(self) -> None:
        sample_csv = (
            "12000000,,instructions,4000000,100.00,,\n"
            "6000000,,cycles,4000000,100.00,,\n"
            "2000000,,branches,4000000,100.00,,\n"
            "15000,,branch-misses,4000000,100.00,,\n"
            "<not supported>,,LLC-load-misses,0,0.00,,\n"
        )
        parsed = gap_manifest.parse_perf_stat_csv(sample_csv)
        self.assertEqual(parsed["instructions"], 12000000)
        self.assertEqual(parsed["cycles"], 6000000)
        self.assertAlmostEqual(float(parsed["ipc"]), 2.0)
        self.assertAlmostEqual(float(parsed["branch_miss_pct"]), 0.75)
        self.assertNotIn("LLC-load-misses", parsed)

    def test_win32_job_compile_metrics_used_when_available(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            out_bin = Path(td) / "out.exe"

            def fake_run_one(_cmd, cwd=None, timeout_s=None):
                out_bin.write_bytes(b"MZ" + b"\x00" * 64)
                return rusage.RunSample(
                    wall_s=0.42,
                    max_rss_bytes=int(48.5 * 1024 * 1024),
                    user_s=0.25,
                    sys_s=0.10,
                    stdout=b"",
                    stderr=b"",
                    returncode=0,
                    rss_curve=(),
                )

            cmd = ["bash", str(opt_levels.PRODUCT_COMPILER_RUNNER), "xu.exe", "build", "a.xu", "-o", str(out_bin)]
            with (
                mock.patch.object(opt_levels, "run_one", side_effect=fake_run_one),
                mock.patch.object(opt_levels.sys, "platform", "win32"),
                mock.patch.object(rusage, "WIN32_JOB_LAST_OK", True),
            ):
                err, stats = opt_levels.timed_compile(cmd, out_bin, iters=1, discard_first=False)
                self.assertIsNone(err)
                assert stats is not None
                self.assertAlmostEqual(stats.med_cpu_s, 0.35)
                self.assertAlmostEqual(stats.med_rss_mib, 48.5)

            with (
                mock.patch.object(opt_levels, "run_one", side_effect=fake_run_one),
                mock.patch.object(opt_levels.sys, "platform", "win32"),
                mock.patch.object(rusage, "WIN32_JOB_LAST_OK", False),
            ):
                err2, stats2 = opt_levels.timed_compile(cmd, out_bin, iters=1, discard_first=False)
                self.assertIsNone(err2)
                assert stats2 is not None
                self.assertTrue(math.isnan(stats2.med_cpu_s))
                self.assertTrue(math.isnan(stats2.med_rss_mib))


if __name__ == "__main__":
    unittest.main()
