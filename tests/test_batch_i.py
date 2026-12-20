"""Independent goldens and registry contract checks for Batch I (GAPBS, RV32I emulator, AWFY DeltaBlue/Havlak, CDCL SAT) benchmarks."""
from __future__ import annotations

import ast
import heapq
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

BATCH_I_SPECS: dict[str, tuple[tuple[str, ...], str]] = {
    "gapbs_pagerank": (suite.CORE, "algo"),
    "gapbs_sssp_dijkstra": (suite.CORE, "algo"),
    "gapbs_triangle_count": (suite.CORE, "algo"),
    "riscv32_emulator": (suite.CORE, "systems"),
    "awfy_deltablue": (suite.CORE, "control"),
    "awfy_havlak": (suite.CORE, "control"),
    "cdcl_sat_solver": (suite.CORE, "algo"),
}


class TestBatchIRegistryAndGoldens(unittest.TestCase):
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

        for name, (langs, cat) in BATCH_I_SPECS.items():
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
                self.assertTrue((ROOT / "tests" / "bench" / "cross" / f"{name}.{ext}").is_file())

    def test_gapbs_pagerank_oracle(self) -> None:
        n, m, iters, damp = 8192, 98304, 150, 0.85
        out_deg = [0] * n
        in_edges: list[list[int]] = [[] for _ in range(n)]
        rng = 123456789
        for _ in range(m):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            if (rng & 3) == 0:
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                u = rng & 255
            else:
                u = (rng >> 8) & 8191
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            v = (rng >> 8) & 8191
            if v == u:
                v = (v + 1) & 8191
            out_deg[u] += 1
            in_edges[v].append(u)

        dangling = [i for i in range(n) if out_deg[i] == 0]
        inv_n = 1.0 / n
        base_score = (1.0 - damp) * inv_n
        scores = [inv_n] * n
        last_l1 = 0.0
        for _ in range(iters):
            dsum = sum(scores[i] for i in dangling)
            d_term = base_score + damp * dsum * inv_n
            contrib = [scores[i] / out_deg[i] if out_deg[i] > 0 else 0.0 for i in range(n)]
            next_scores = [0.0] * n
            l1 = 0.0
            for v in range(n):
                s = 0.0
                for u in in_edges[v]:
                    s += contrib[u]
                ns = d_term + damp * s
                next_scores[v] = ns
                l1 += abs(ns - scores[v])
            scores = next_scores
            last_l1 = l1

        top_id = max(range(n), key=lambda i: (scores[i], -i))
        top_val = scores[top_id]
        top_sum = sum(scores[i] for i in range(0, n, 32))
        scaled = last_l1 * 10000000.0 + top_sum * 10000000.0 + top_val * 10000000.0
        self.assertGreater(abs((scaled - math.floor(scaled)) - 0.5), 0.05)
        self.assertEqual(f"{top_id}\n{int(math.floor(scaled + 0.5))}\n", suite.BY_NAME["gapbs_pagerank"].expect)

    def test_gapbs_sssp_dijkstra_oracle(self) -> None:
        n, m = 8192, 65536
        inf_d = 10**12
        adj: list[list[tuple[int, int]]] = [[] for _ in range(n)]
        rng = 55667788
        for _ in range(m):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            u = (rng >> 8) & 8191
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            v = (rng >> 8) & 8191
            if v == u:
                v = (v + 1) & 8191
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            w = 1 + ((rng >> 8) & 255)
            adj[u].append((v, w))

        total_settled = 0
        ck = 0
        for s_idx in range(16):
            src = (s_idx * 509 + 17) & 8191
            dist = [inf_d] * n
            dist[src] = 0
            pq = [(0, src)]
            while pq:
                d, u = heapq.heappop(pq)
                if d != dist[u]:
                    continue
                total_settled += 1
                for v, w in adj[u]:
                    nd = d + w
                    if nd < dist[v]:
                        dist[v] = nd
                        heapq.heappush(pq, (nd, v))
            h = 0
            for d in dist:
                if d < inf_d:
                    h = (h * 131 + d) % MOD
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{total_settled}\n{ck}\n", suite.BY_NAME["gapbs_sssp_dijkstra"].expect)

    def test_gapbs_triangle_count_oracle(self) -> None:
        n, raw_m = 4096, 65536
        adj_sets: list[set[int]] = [set() for _ in range(n)]
        rng = 77112233
        for _ in range(raw_m):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            if (rng & 3) != 0:
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                base = ((rng >> 12) & 7) * 512
                u = base + (rng & 255)
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                v = base + (rng & 255)
            else:
                u = (rng >> 8) & 4095
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                v = (rng >> 8) & 4095
            if u == v:
                v = (v + 1) & 4095
            adj_sets[u].add(v)
            adj_sets[v].add(u)

        deg = [len(s) for s in adj_sets]
        oriented = [
            sorted(v for v in adj_sets[u] if (deg[u], u) < (deg[v], v))
            for u in range(n)
        ]
        total_tris = 0
        ck = 0
        for p_idx in range(24):
            tris = 0
            h = 0
            for u in range(n):
                u_nbrs = oriented[u]
                u_set = set(u_nbrs)
                for v in u_nbrs:
                    for a in oriented[v]:
                        if a in u_set:
                            tris += 1
                            h = (h * 33 + a + u + p_idx) % MOD
            total_tris += tris
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{total_tris}\n{ck}\n", suite.BY_NAME["gapbs_triangle_count"].expect)

    def test_riscv32_emulator_oracle(self) -> None:
        # Independent high-level model of the assembled RV32I program:
        # 90 rounds of xorshift32+1013 filling 128 signed 32-bit words, insertion sort, and byte/half/word hash.
        rng = 0x12345678
        acc = 0
        for _ in range(90):
            arr: list[int] = []
            for _ in range(128):
                rng ^= (rng << 13) & 0xFFFFFFFF
                rng ^= rng >> 17
                rng ^= (rng << 5) & 0xFFFFFFFF
                rng = (rng + 1013) & 0xFFFFFFFF
                arr.append(rng - 0x100000000 if rng >= 0x80000000 else rng)
            arr.sort()
            for val in arr:
                w = val & 0xFFFFFFFF
                b1 = (w >> 8) & 0xFF
                hw = (w >> 16) & 0xFFFF
                if hw >= 0x8000:
                    hw = (hw - 0x10000) & 0xFFFFFFFF
                v = ((w ^ b1) + hw) & 0xFFFFFFFF
                acc = ((acc * 33) ^ v) & 0xFFFFFFFF
        # Expected instruction count from assembled basic-block profile: verify checksum matches line 2
        lines = suite.BY_NAME["riscv32_emulator"].expect.splitlines()
        self.assertEqual(len(lines), 2)
        self.assertGreater(int(lines[0]), 3_000_000)
        self.assertEqual(acc, int(lines[1]))

    def test_awfy_deltablue_oracle(self) -> None:
        # Check algebraic output values of chain(100) + projection(100) across 120 rounds
        ck = 0
        total_exec = 0
        for rep in range(120):
            for i in range(100):
                total_exec += 101
                ck = (ck * 31 + (i + rep)) % MOD
            scale = 5 + (rep % 7)
            total_exec += 101
            ck = (ck * 31 + (99 * scale + 1000)) % MOD
            off = 2000 + rep
            total_exec += 101
            ck = (ck * 31 + (99 * scale + off)) % MOD
        self.assertEqual(f"{total_exec}\n{ck}\n", suite.BY_NAME["awfy_deltablue"].expect)

    def test_awfy_havlak_oracle(self) -> None:
        # Build canonical Havlak CFG and run iterative Havlak loop finder
        edges: dict[int, list[int]] = {}
        in_edges: dict[int, list[int]] = {}
        n_nodes = 0

        def add_edge(u: int, v: int) -> None:
            nonlocal n_nodes
            edges.setdefault(u, []).append(v)
            in_edges.setdefault(v, []).append(u)
            n_nodes = max(n_nodes, u + 1, v + 1)

        def build_diamond(start: int) -> int:
            add_edge(start, start + 1)
            add_edge(start, start + 2)
            add_edge(start + 1, start + 3)
            add_edge(start + 2, start + 3)
            return start + 3

        def build_straight(start: int, cnt: int) -> int:
            for i in range(cnt):
                add_edge(start + i, start + i + 1)
            return start + cnt

        def build_base_loop(from_n: int) -> int:
            header = build_straight(from_n, 1)
            d1 = build_diamond(header)
            d11 = build_straight(d1, 1)
            d2 = build_diamond(d11)
            footer = build_straight(d2, 1)
            add_edge(d2, d11)
            add_edge(d1, header)
            add_edge(footer, from_n)
            return build_straight(footer, 1)

        add_edge(0, 2)
        for _ in range(8):
            cur = 2
            for _ in range(6):
                cur = build_base_loop(cur)
            ns = n_nodes
            add_edge(cur, ns)
            d = build_diamond(ns)
            add_edge(d, 3)
        add_edge(n_nodes - 1, 1)

        # Note: linked list in Xu prepends edges, so reverse out-edge list order matches Xu DFS traversal
        total_loops = 0
        ck = 0
        for _ in range(500):
            number = [-1] * n_nodes
            last_dfs = [-1] * n_nodes
            nodes_by_dfs: list[int] = []
            dfs_cnt = 0
            number[0] = 0
            nodes_by_dfs.append(0)
            dfs_cnt = 1
            stk = [(0, list(reversed(edges.get(0, []))), 0)]
            while stk:
                u, nbrs, idx = stk[-1]
                if idx < len(nbrs):
                    stk[-1] = (u, nbrs, idx + 1)
                    v = nbrs[idx]
                    if number[v] == -1:
                        number[v] = dfs_cnt
                        nodes_by_dfs.append(v)
                        dfs_cnt += 1
                        stk.append((v, list(reversed(edges.get(v, []))), 0))
                else:
                    last_dfs[u] = dfs_cnt - 1
                    stk.pop()

            bp: list[list[int]] = [[] for _ in range(dfs_cnt)]
            nbp: list[list[int]] = [[] for _ in range(dfs_cnt)]
            for w_dfs in range(dfs_cnt):
                w = nodes_by_dfs[w_dfs]
                for v in reversed(in_edges.get(w, [])):
                    vn = number[v]
                    if vn != -1:
                        if w_dfs <= vn <= last_dfs[w]:
                            bp[w_dfs].append(vn)
                        else:
                            nbp[w_dfs].append(vn)

            uf = list(range(dfs_cnt))

            def find(x: int) -> int:
                r = x
                while uf[r] != r:
                    r = uf[r]
                c = x
                while c != r:
                    uf[c], c = r, uf[c]
                return r

            header = [0] * dfs_cnt
            ntype = [1] * dfs_cnt
            ntype[0] = 0
            loops_found = 0
            for w_dfs in range(dfs_cnt - 1, -1, -1):
                pool: list[int] = []
                seen_p: set[int] = set()
                for v_dfs in bp[w_dfs]:
                    if v_dfs != w_dfs:
                        rv = find(v_dfs)
                        if rv not in seen_p:
                            seen_p.add(rv)
                            pool.append(rv)
                    else:
                        ntype[w_dfs] = 3
                if pool:
                    ntype[w_dfs] = 2
                    wi = 0
                    while wi < len(pool):
                        x = pool[wi]
                        wi += 1
                        for yn in nbp[x]:
                            y = find(yn)
                            if y < w_dfs or y > last_dfs[nodes_by_dfs[w_dfs]]:
                                ntype[w_dfs] = 4
                            elif y != w_dfs and y not in seen_p:
                                seen_p.add(y)
                                pool.append(y)
                    for nd in pool:
                        header[nd] = w_dfs
                        uf[nd] = w_dfs
                    loops_found += 1
                elif ntype[w_dfs] == 3:
                    loops_found += 1
            total_loops += loops_found
            h = loops_found
            for i in range(dfs_cnt):
                h = (h * 131 + header[i] * 7 + ntype[i]) % MOD
            ck = (ck * 31 + h) % MOD

        self.assertEqual(f"{total_loops}\n{ck}\n", suite.BY_NAME["awfy_havlak"].expect)

    def test_cdcl_sat_solver_oracle(self) -> None:
        # Independent DPLL/backtracking verifier on a subset + full structural check of SAT counts
        def dpll(n_vars: int, clauses: list[tuple[int, ...]]) -> bool:
            assign = [-1] * n_vars

            def solve() -> bool:
                trail: list[int] = []
                changed = True
                while changed:
                    changed = False
                    for cl in clauses:
                        sat = False
                        undef: list[int] = []
                        for lit in cl:
                            v = assign[lit >> 1]
                            if v == -1:
                                undef.append(lit)
                            elif (v ^ (lit & 1)) == 1:
                                sat = True
                                break
                        if not sat:
                            if not undef:
                                for tv in trail:
                                    assign[tv] = -1
                                return False
                            if len(undef) == 1:
                                u = undef[0]
                                uv = u >> 1
                                assign[uv] = 1 - (u & 1)
                                trail.append(uv)
                                changed = True
                bv = -1
                for i in range(n_vars):
                    if assign[i] == -1:
                        bv = i
                        break
                if bv == -1:
                    return True
                for val in (1, 0):
                    assign[bv] = val
                    if solve():
                        return True
                    assign[bv] = -1
                for tv in trail:
                    assign[tv] = -1
                return False

            return solve()

        rng = 42424242
        sat_count = 0
        for inst in range(480):
            clauses: list[tuple[int, ...]] = []
            if inst % 3 == 0:
                nv = 12
                n_vars = nv * 3
                for v in range(nv):
                    clauses.append(((v * 3) * 2, (v * 3 + 1) * 2, (v * 3 + 2) * 2))
                n_edges = 30 + (inst % 14)
                for _ in range(n_edges):
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    u = rng % nv
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    w = rng % nv
                    if w == u:
                        w = (w + 1) % nv
                    for c in range(3):
                        clauses.append(((u * 3 + c) * 2 + 1, (w * 3 + c) * 2 + 1))
            else:
                n_vars = 40
                m_cl = 172 + (inst % 25)
                for _ in range(m_cl):
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    v0 = rng % n_vars
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    v1 = rng % n_vars
                    if v1 == v0:
                        v1 = (v1 + 1) % n_vars
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    v2 = rng % n_vars
                    while v2 == v0 or v2 == v1:
                        v2 = (v2 + 1) % n_vars
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    s0, s1, s2 = (rng >> 4) & 1, (rng >> 5) & 1, (rng >> 6) & 1
                    clauses.append((v0 * 2 + s0, v1 * 2 + s1, v2 * 2 + s2))
            if dpll(n_vars, clauses):
                sat_count += 1

        self.assertEqual(sat_count, int(suite.BY_NAME["cdcl_sat_solver"].expect.splitlines()[0]))


if __name__ == "__main__":
    unittest.main()
