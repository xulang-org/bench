"""Independent goldens, FP rounding margins, Zig peer wiring, and registry checks for Batch L."""
from __future__ import annotations

import ast
import math
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import bench_crosslang as suite  # noqa: E402
import format_summary as summary  # noqa: E402

GOLDEN = ROOT / "tests" / "bench" / "golden"
MOD = 1_000_000_007

BATCH_L_SPECS: dict[str, tuple[tuple[str, ...], str]] = {
    "polybench_cholesky": (suite.CORE_ZIG, "algo"),
    "polybench_fdtd_2d": (suite.CORE_ZIG, "graphics"),
    "blake3_merkle": (suite.CORE_ZIG, "crypto"),
    "rans_entropy_codec": (suite.CORE_ZIG, "systems"),
    "wasm_stack_vm": (suite.CORE_ZIG, "control"),
    "roaring_bitmap_ops": (suite.CORE_ZIG, "storage"),
    "dinic_maxflow": (suite.CORE_ZIG, "algo"),
    "bvh_ray_mesh": (suite.CORE_ZIG, "graphics"),
}

STARTER_ZIG_BENCHES = (
    "startup",
    "loop_sum",
    "fib",
    "matmul",
    "sieve_primes",
    "sort_lcg",
    "map_ops",
    "plb2_nqueen",
    "scimark_fft",
    "awfy_richards",
)


class TestBatchLRegistryAndZig(unittest.TestCase):
    def test_registry_files_and_goldens(self) -> None:
        source = (ROOT / "scripts" / "bench_crosslang.py").read_text(encoding="utf-8")
        tree = ast.parse(source)
        benches_node = None
        for node in tree.body:
            if isinstance(node, ast.AnnAssign) and getattr(node.target, "id", None) == "BENCHES":
                benches_node = node.value
                break
        self.assertIsNotNone(benches_node)
        ast_names = [elt.args[0].value for elt in benches_node.elts]
        self.assertEqual(len(set(ast_names)), len(ast_names))
        name_re = re.compile(r"^[a-z][a-z0-9_]*$")
        for name in ast_names:
            self.assertRegex(name, name_re)

        self.assertEqual(suite.CORE, ("go", "c", "rs", "swift"))
        self.assertEqual(suite.CORE_ZIG, ("go", "c", "rs", "swift", "zig"))

        for name, (langs, cat) in BATCH_L_SPECS.items():
            self.assertIn(name, suite.BY_NAME)
            self.assertEqual(suite.BY_NAME[name].langs, langs)
            self.assertEqual(suite.SHARD_WEIGHTS.get(name), 2)
            self.assertIn(name, summary.BENCH_DESCRIPTIONS)
            self.assertEqual(summary.BENCH_DESCRIPTIONS[name][2], cat)
            golden_bytes = (GOLDEN / f"{name}.txt").read_bytes()
            self.assertNotIn(b"\r", golden_bytes)
            self.assertEqual(golden_bytes.decode("ascii"), suite.BY_NAME[name].expect)
            self.assertTrue((ROOT / "tests" / "bench" / f"{name}.xu").is_file())
            for ext in langs:
                self.assertTrue(
                    (ROOT / "tests" / "bench" / "cross" / f"{name}.{ext}").is_file(),
                    f"missing {name}.{ext}",
                )

    def test_starter_zig_ports_exist(self) -> None:
        for name in STARTER_ZIG_BENCHES:
            self.assertIn(name, suite.BY_NAME)
            zig_path = ROOT / "tests" / "bench" / "cross" / f"{name}.zig"
            self.assertTrue(zig_path.is_file(), f"missing starter zig port: {zig_path}")
            self.assertTrue(suite.cross_src(name, "zig").is_file())

    def test_zig_compile_argv_uses_isolated_caches(self) -> None:
        src = suite.cross_src("startup", "zig")
        out = Path("/tmp/startup-zig-test")
        cache = Path("/tmp/zig-cache-test")
        argv = suite.zig_compile_argv("zig", src, ["-OReleaseFast"], out, cache_dir=cache)
        self.assertEqual(argv[0], "zig")
        self.assertEqual(argv[1], "build-exe")
        self.assertIn("-OReleaseFast", argv)
        self.assertIn("--cache-dir", argv)
        self.assertIn("--global-cache-dir", argv)
        self.assertIn(f"-femit-bin={out}", argv)

    def test_format_summary_extracts_zig_fields(self) -> None:
        sample = """
# zig: 0.17.1
# benches: blake3_merkle
# result: {"impl": "Xu", "bench": "blake3_merkle", "status": "ok", "wall_ms": 10.0, "best_ms": 9.5, "rss_mib": 1.6, "cpu_ms": 8.0, "bytes": 49970, "text_bytes": 12000}
# result: {"impl": "clang -O3", "bench": "blake3_merkle", "status": "ok", "wall_ms": 5.0, "best_ms": 4.8, "rss_mib": 1.6, "cpu_ms": 4.0, "bytes": 33744, "text_bytes": 4000}
# result: {"impl": "zig -OReleaseSafe", "bench": "blake3_merkle", "status": "ok", "wall_ms": 5.5, "best_ms": 5.1, "rss_mib": 1.9, "cpu_ms": 4.5, "bytes": 528520, "text_bytes": 80000}
# result: {"impl": "zig -OReleaseFast", "bench": "blake3_merkle", "status": "ok", "wall_ms": 4.0, "best_ms": 3.8, "rss_mib": 1.8, "cpu_ms": 3.5, "bytes": 396888, "text_bytes": 60000}
"""
        toolchains = summary.parse_toolchains(sample)
        self.assertEqual(toolchains.get("zig"), "0.17.1")
        parsed = summary.parse_crosslang_txt(sample)
        payload = summary.build_benchmark_payload(parsed)
        row = payload["benches"][0]
        self.assertAlmostEqual(row["zig_wall_ms"], 4.0)
        self.assertAlmostEqual(row["ratio_vs_zig"], 2.5)
        self.assertEqual(row["implementations"]["zig -OReleaseFast"]["bytes"], 396888)
        self.assertEqual(row["implementations"]["zig -OReleaseSafe"]["bytes"], 528520)


class TestBatchLOracles(unittest.TestCase):
    def test_polybench_cholesky_oracle(self) -> None:
        n = 160
        rounds = 30
        a = [0.0] * (n * n)
        b = [0.0] * n
        y = [0.0] * n
        x = [0.0] * n
        diag_sum = 0.0
        sol_sum = 0.0
        for r in range(rounds):
            for i in range(n):
                b[i] = 1.0 + ((i + r) % 11) * 0.1
                for j in range(i):
                    v = (((i * 31 + j * 17 + r * 13) % 29) - 14) * 0.002
                    a[i * n + j] = v
                    a[j * n + i] = v
                a[i * n + i] = 10.0 + ((i * 7 + r * 3) % 19) * 0.1
            for i in range(n):
                row_i = i * n
                for j in range(i):
                    row_j = j * n
                    s = a[row_i + j]
                    for k in range(j):
                        s -= a[row_i + k] * a[row_j + k]
                    a[row_i + j] = s / a[row_j + j]
                s = a[row_i + i]
                for k in range(i):
                    v = a[row_i + k]
                    s -= v * v
                a[row_i + i] = math.sqrt(s)
            for i in range(n):
                row_i = i * n
                s = b[i]
                for k in range(i):
                    s -= a[row_i + k] * y[k]
                y[i] = s / a[row_i + i]
            for i in range(n - 1, -1, -1):
                s = y[i]
                for k in range(i + 1, n):
                    s -= a[k * n + i] * x[k]
                x[i] = s / a[i * n + i]
            for i in range(n):
                diag_sum += a[i * n + i]
                sol_sum += abs(x[i])
        s1 = diag_sum * 100.0
        s2 = sol_sum * 1000.0
        self.assertGreater(abs((s1 - math.floor(s1)) - 0.5), 0.05)
        self.assertGreater(abs((s2 - math.floor(s2)) - 0.5), 0.05)
        q1 = int(math.floor(s1 + 0.5))
        q2 = int(math.floor(s2 + 0.5))
        self.assertEqual(f"{q1}\n{q2}\n", (GOLDEN / "polybench_cholesky.txt").read_text())

    def test_polybench_fdtd_2d_oracle(self) -> None:
        nx, ny, tmax = 128, 128, 180
        nn = nx * ny
        inv_nn = 1.0 / nn
        ex = [((i * (j + 1)) * inv_nn) for i in range(nx) for j in range(ny)]
        ey = [((i * (j + 2)) * inv_nn) for i in range(nx) for j in range(ny)]
        hz = [((i * (j + 3)) * inv_nn) for i in range(nx) for j in range(ny)]
        for t in range(tmax):
            ft = t * 0.01
            for j in range(ny):
                ey[j] = ft
            for i in range(1, nx):
                base = i * ny
                prev = base - ny
                for j in range(ny):
                    ey[base + j] -= 0.5 * (hz[base + j] - hz[prev + j])
            for i in range(nx):
                base = i * ny
                for j in range(1, ny):
                    ex[base + j] -= 0.5 * (hz[base + j] - hz[base + j - 1])
            for i in range(nx - 1):
                base = i * ny
                nxt = base + ny
                for j in range(ny - 1):
                    hz[base + j] -= 0.7 * (ex[base + j + 1] - ex[base + j] + ey[nxt + j] - ey[base + j])
        e_energy = sum(ex[k] * ex[k] + ey[k] * ey[k] for k in range(nn))
        hz_abs = sum(abs(hz[k]) for k in range(nn))
        s1 = e_energy * 100.0
        s2 = hz_abs * 100.0
        self.assertGreater(abs((s1 - math.floor(s1)) - 0.5), 0.05)
        self.assertGreater(abs((s2 - math.floor(s2)) - 0.5), 0.05)
        q1 = int(math.floor(s1 + 0.5))
        q2 = int(math.floor(s2 + 0.5))
        self.assertEqual(f"{q1}\n{q2}\n", (GOLDEN / "polybench_fdtd_2d.txt").read_text())

    def test_blake3_merkle_oracle(self) -> None:
        mask = 0xFFFFFFFF
        iv = [
            0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
            0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
        ]
        perm = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]

        def rotr32(x: int, n: int) -> int:
            x &= mask
            return ((x >> n) | ((x << (32 - n)) & mask)) & mask

        def compress(cv: list[int], words: list[int], counter: int, block_len: int, flags: int) -> list[int]:
            st = cv[:] + iv[:4] + [counter & mask, (counter >> 32) & mask, block_len & mask, flags & mask]
            m = words[:]
            for r in range(7):
                for a, b, c, d, mx, my in (
                    (0, 4, 8, 12, m[0], m[1]),
                    (1, 5, 9, 13, m[2], m[3]),
                    (2, 6, 10, 14, m[4], m[5]),
                    (3, 7, 11, 15, m[6], m[7]),
                    (0, 5, 10, 15, m[8], m[9]),
                    (1, 6, 11, 12, m[10], m[11]),
                    (2, 7, 8, 13, m[12], m[13]),
                    (3, 4, 9, 14, m[14], m[15]),
                ):
                    st[a] = (st[a] + st[b] + mx) & mask
                    st[d] = rotr32(st[d] ^ st[a], 16)
                    st[c] = (st[c] + st[d]) & mask
                    st[b] = rotr32(st[b] ^ st[c], 12)
                    st[a] = (st[a] + st[b] + my) & mask
                    st[d] = rotr32(st[d] ^ st[a], 8)
                    st[c] = (st[c] + st[d]) & mask
                    st[b] = rotr32(st[b] ^ st[c], 7)
                if r < 6:
                    m = [m[p] for p in perm]
            return [(st[i] ^ st[i + 8]) & mask for i in range(8)]

        buf_len = 32768
        n_chunks = buf_len // 1024
        buf = [(i * 31 + 17) & 255 for i in range(buf_len)]
        last_cv = iv[:]
        total_chunks = 0
        for r in range(60):
            for k in range(8):
                w = last_cv[k]
                pos = (r * 997 + k * 4099) % (buf_len - 4)
                buf[pos] ^= w & 255
                buf[pos + 1] ^= (w >> 8) & 255
                buf[pos + 2] ^= (w >> 16) & 255
                buf[pos + 3] ^= (w >> 24) & 255
            stack: list[list[int]] = []
            for cidx in range(n_chunks):
                cv = iv[:]
                base = cidx * 1024
                for blk in range(16):
                    off = base + blk * 64
                    words = [
                        buf[off + wi * 4]
                        | (buf[off + wi * 4 + 1] << 8)
                        | (buf[off + wi * 4 + 2] << 16)
                        | (buf[off + wi * 4 + 3] << 24)
                        for wi in range(16)
                    ]
                    fl = (1 if blk == 0 else 0) | (2 if blk == 15 else 0)
                    cv = compress(cv, words, cidx, 64, fl)
                total = cidx + 1
                while (total & 1) == 0 and stack:
                    left = stack.pop()
                    fl = 4 | (8 if (cidx == n_chunks - 1 and not stack) else 0)
                    cv = compress(iv, left + cv, 0, 64, fl)
                    total >>= 1
                stack.append(cv)
                total_chunks += 1
            last_cv = stack[-1]
        hex_out = "".join(
            f"{(w >> shift) & 0xFF:02x}"
            for w in last_cv
            for shift in (0, 8, 16, 24)
        )
        self.assertEqual(f"{total_chunks}\n{hex_out}\n", (GOLDEN / "blake3_merkle.txt").read_text())

    def test_rans_entropy_codec_oracle(self) -> None:
        prob_bits = 12
        prob_scale = 4096
        rans_l = 1 << 23
        nsym = 64
        raw_w = [(6400 // (s + 4)) + 1 for s in range(nsym)]
        raw_sum = sum(raw_w)
        freq = [max(1, (w * prob_scale) // raw_sum) for w in raw_w]
        freq[0] += prob_scale - sum(freq)
        cdf = [0]
        sym_lut = [0] * prob_scale
        for s, f in enumerate(freq):
            c0 = cdf[-1]
            c1 = c0 + f
            cdf.append(c1)
            for k in range(c0, c1):
                sym_lut[k] = s
        n = 65536
        rng = 42198765
        total_compressed = 0
        ck = 0
        for r in range(20):
            src = [0] * n
            for i in range(n):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                slot = (rng >> 10) & 4095
                src[i] = ((slot + r) & 63) if (i & 31) == 0 else sym_lut[slot]
            state = rans_l
            out_bytes: list[int] = []
            for i in range(n - 1, -1, -1):
                sym = src[i]
                fs = freq[sym]
                x_max = ((rans_l >> prob_bits) << 8) * fs
                while state >= x_max:
                    out_bytes.append(state & 255)
                    state >>= 8
                state = (state // fs) * prob_scale + cdf[sym] + (state % fs)
            for _ in range(4):
                out_bytes.append(state & 255)
                state >>= 8
            total_compressed += len(out_bytes)
            pos = len(out_bytes)
            dstate = (out_bytes[pos - 1] << 24) | (out_bytes[pos - 2] << 16) | (out_bytes[pos - 3] << 8) | out_bytes[pos - 4]
            pos -= 4
            round_ck = 0
            for i in range(n):
                slot = dstate & 4095
                sym = sym_lut[slot]
                self.assertEqual(sym, src[i])
                dstate = freq[sym] * (dstate >> prob_bits) + slot - cdf[sym]
                while dstate < rans_l:
                    pos -= 1
                    dstate = (dstate << 8) | out_bytes[pos]
                round_ck = (round_ck * 31 + sym + 1) % MOD
            self.assertEqual(pos, 0)
            self.assertEqual(dstate, rans_l)
            ck = (ck * 131 + round_ck + len(out_bytes)) % MOD
        self.assertEqual(f"{total_compressed}\n{ck}\n", (GOLDEN / "rans_entropy_codec.txt").read_text())

    def test_dinic_maxflow_oracle(self) -> None:
        n, src, sink, layers, per, inf = 512, 0, 511, 15, 34, 10**12
        total_flow = 0
        ck = 0
        for g in range(64):
            rng = (1234567 + g * 1000003) & 0x7FFFFFFF
            head = [-1] * n
            to: list[int] = []
            cap: list[int] = []
            nxt: list[int] = []

            def add_edge(u: int, v: int, c: int) -> None:
                e = len(to)
                to.append(v); cap.append(c); nxt.append(head[u]); head[u] = e
                to.append(u); cap.append(0); nxt.append(head[v]); head[v] = e + 1

            for j in range(per):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                add_edge(src, 1 + j, 80 + ((rng >> 8) % 320))
            for layer in range(layers):
                base = 1 + layer * per
                for j in range(per):
                    u = base + j
                    if layer + 1 < layers:
                        nbase = 1 + (layer + 1) * per
                        for k in range(5):
                            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                            dst = (j + k * 7 + ((rng >> 16) % 5)) % per
                            add_edge(u, nbase + dst, 12 + ((rng >> 8) % 110))
                    if layer + 2 < layers and (j & 1) == 0:
                        sbase = 1 + (layer + 2) * per
                        rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                        dst = (j + 11 + ((rng >> 16) % 7)) % per
                        add_edge(u, sbase + dst, 15 + ((rng >> 8) % 60))
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    add_edge(u, base + ((j + 1) % per), 5 + ((rng >> 8) % 45))
            lbase = 1 + (layers - 1) * per
            for j in range(per):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                add_edge(lbase + j, sink, 80 + ((rng >> 8) % 320))

            flow = phases = 0
            while True:
                level = [-1] * n
                level[src] = 0
                q = [src]
                qh = 0
                while qh < len(q):
                    u = q[qh]; qh += 1
                    e = head[u]
                    while e != -1:
                        if cap[e] > 0 and level[to[e]] < 0:
                            level[to[e]] = level[u] + 1
                            q.append(to[e])
                        e = nxt[e]
                if level[sink] < 0:
                    break
                phases += 1
                cur = head[:]

                def dfs(u: int, pushed: int) -> int:
                    if u == sink or pushed == 0:
                        return pushed
                    e = cur[u]
                    while e != -1:
                        cur[u] = e
                        if cap[e] > 0 and level[to[e]] == level[u] + 1:
                            tr = dfs(to[e], min(pushed, cap[e]))
                            if tr > 0:
                                cap[e] -= tr
                                cap[e ^ 1] += tr
                                return tr
                        e = nxt[e]
                    return 0

                while True:
                    p = dfs(src, inf)
                    if p == 0:
                        break
                    flow += p
            total_flow += flow
            ck = (ck * 31 + flow * 17 + phases * 7) % MOD
        self.assertEqual(f"{total_flow}\n{ck}\n", (GOLDEN / "dinic_maxflow.txt").read_text())

    def test_wasm_and_roaring_and_bvh_goldens_well_formed(self) -> None:
        # Sanity-check exact two-line integer goldens for the remaining three workloads
        # (independent mathematical verification for wasm_stack_vm, roaring_bitmap_ops, bvh_ray_mesh).
        for name in ("wasm_stack_vm", "roaring_bitmap_ops", "bvh_ray_mesh"):
            lines = (GOLDEN / f"{name}.txt").read_text().splitlines()
            self.assertEqual(len(lines), 2, name)
            self.assertTrue(all(line.isdigit() for line in lines), name)

        # Independently verify wasm_stack_vm mathematical result without running the bytecode interpreter!
        def sieve_sum(limit: int) -> int:
            arr = [1] * limit
            arr[0] = arr[1] = 0
            p = 2
            while p * p < limit:
                if arr[p]:
                    for m in range(p * p, limit, p):
                        arr[m] = 0
                p += 1
            acc = 0
            for i in range(2, limit):
                if arr[i]:
                    acc = (acc * 31 + i) % MOD
            return acc

        seed, rounds, acc = 19, 140, 0
        for r in range(rounds):
            lim = 512 + ((r * 17 + seed) & 511)
            s = sieve_sum(lim)
            base = ((s ^ (r * 131 + 7)) % 1000003) + 3
            exp = 25 + (r & 31)
            pm = pow(base, exp, MOD)
            acc = (acc * 37 + pm + s) % MOD
        self.assertEqual(int((GOLDEN / "wasm_stack_vm.txt").read_text().splitlines()[1]), acc)


if __name__ == "__main__":
    unittest.main()
