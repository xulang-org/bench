"""Independent goldens, FP rounding margins, and registry checks for Batch K (DES, LBM, Black-Scholes, ML-KEM, Related Posts, Raft, 1BRC, RESP KV)."""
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

BATCH_K_SPECS: dict[str, tuple[tuple[str, ...], str]] = {
    "des_network_sim": (suite.CORE, "control"),
    "lbm_fluid_2d": (suite.CORE, "graphics"),
    "blackscholes_opt": (suite.CORE, "ai"),
    "mlkem_ntt": (suite.CORE, "crypto"),
    "related_post_gen": (suite.CORE, "data"),
    "raft_sim": (suite.CORE, "storage"),
    "onebrc_parallel": (("go", "c", "cpp", "rs"), "concurrency"),
    "resp_kv_concurrent": (("go", "c", "cpp", "rs"), "concurrency"),
}


class TestBatchKRegistryAndGoldens(unittest.TestCase):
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

        for name, (langs, cat) in BATCH_K_SPECS.items():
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

    def test_des_network_sim_oracle(self) -> None:
        n_nodes, n_pkts = 32, 65000
        link_free = [0] * (n_nodes * 4)
        rng = 123987456
        pq: list[tuple[int, int, int, int, int]] = []
        for i in range(32):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            dst = (i + 5 + (rng % 27)) & 31
            heapq.heappush(pq, ((i * 7) + (rng & 15), i, i, dst, 0))
        next_pid = 32
        delivered = total_hops = ck = 0
        while pq:
            now, pid, cur, dst, hops = heapq.heappop(pq)
            if hops == 0 and next_pid < n_pkts:
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                ndst = (cur + 3 + (rng % 29)) & 31
                dt = 8 + ((rng >> 8) & 15)
                heapq.heappush(pq, (now + dt, next_pid, cur, ndst, 0))
                next_pid += 1
            if cur == dst:
                delivered += 1
                total_hops += hops
                ck = (ck * 31 + pid + hops * 17 + (now & 4095)) % MOD
            else:
                cr, cc = cur >> 3, cur & 7
                dr, dc = dst >> 3, dst & 7
                if cc < dc:
                    d, nxt = 3, cur + 1
                elif cc > dc:
                    d, nxt = 2, cur - 1
                elif cr < dr:
                    d, nxt = 1, cur + 8
                else:
                    d, nxt = 0, cur - 8
                lidx = cur * 4 + d
                tx_start = now if now >= link_free[lidx] else link_free[lidx]
                tx_done = tx_start + 3 + (pid & 3)
                link_free[lidx] = tx_done
                heapq.heappush(pq, (tx_done + 5, pid, nxt, dst, hops + 1))
        self.assertEqual(f"{delivered}\n{(ck * 13 + total_hops) % MOD}\n", (GOLDEN / "des_network_sim.txt").read_text())

    def test_lbm_fluid_2d_oracle(self) -> None:
        nx, ny, steps = 64, 64, 140
        omega = 1.0 / 0.8
        u_lid = 0.08
        cx = [0, 1, 0, -1, 0, 1, -1, -1, 1]
        cy = [0, 0, 1, 0, -1, 1, 1, -1, -1]
        opp = [0, 3, 4, 1, 2, 7, 8, 5, 6]
        wt = [4.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0]

        solid = [0] * (nx * ny)
        for y in range(ny):
            for x in range(nx):
                dx, dy = x - 24, y - 28
                if x == 0 or x == nx - 1 or y == 0 or y == ny - 1 or (dx * dx + dy * dy <= 36):
                    solid[y * nx + x] = 1
        f = [wt[d] for _ in range(nx * ny) for d in range(9)]
        f_next = f[:]
        ux_arr = [0.0] * (nx * ny)
        uy_arr = [0.0] * (nx * ny)

        for _ in range(steps):
            for yi in range(ny):
                row_off = yi * nx
                for xi in range(nx):
                    idx = row_off + xi
                    if solid[idx] == 0:
                        base = idx * 9
                        f0, f1, f2, f3, f4, f5, f6, f7, f8 = f[base : base + 9]
                        rho = f0 + f1 + f2 + f3 + f4 + f5 + f6 + f7 + f8
                        inv_rho = 1.0 / rho
                        ux = ((f1 - f3) + (f5 - f6 - f7 + f8)) * inv_rho
                        uy = ((f2 - f4) + (f5 + f6 - f7 - f8)) * inv_rho
                        ux_arr[idx] = ux
                        uy_arr[idx] = uy
                        u2 = ux * ux + uy * uy
                        for d in range(9):
                            cu = ux * cx[d] + uy * cy[d]
                            feq = wt[d] * rho * (1.0 + 3.0 * cu + 4.5 * cu * cu - 1.5 * u2)
                            fout = f[base + d] * (1.0 - omega) + feq * omega
                            n_idx = (yi + cy[d]) * nx + (xi + cx[d])
                            if solid[n_idx]:
                                f_next[base + opp[d]] = fout
                            else:
                                f_next[n_idx * 9 + d] = fout
            y_top = ny - 2
            for xi in range(1, nx - 1):
                c_idx = y_top * nx + xi
                if solid[c_idx] == 0:
                    base = c_idx * 9
                    f_next[base + 7] -= 6.0 * (1.0 / 36.0) * u_lid
                    f_next[base + 8] += 6.0 * (1.0 / 36.0) * u_lid
            f, f_next = f_next, f

        ke_sum = mom_sum = 0.0
        for yi in range(1, ny - 1):
            for xi in range(1, nx - 1):
                idx = yi * nx + xi
                if solid[idx] == 0:
                    ux, uy = ux_arr[idx], uy_arr[idx]
                    ke_sum += ux * ux + uy * uy
                    mom_sum += ux + abs(uy)
        s1 = ke_sum * 1_000_000.0
        s2 = mom_sum * 100_000.0
        self.assertGreater(abs((s1 - math.floor(s1)) - 0.5), 0.05)
        self.assertGreater(abs((s2 - math.floor(s2)) - 0.5), 0.05)
        q1 = int(math.floor(s1 + 0.5))
        q2 = int(math.floor(s2 + 0.5))
        self.assertEqual(f"{q1}\n{q2}\n", (GOLDEN / "lbm_fluid_2d.txt").read_text())

    def test_blackscholes_opt_oracle(self) -> None:
        def exp_poly(x_in: float) -> float:
            neg = x_in < 0.0
            x = -x_in if neg else x_in
            ln2 = 0.6931471805599453
            k = 0
            while x > 0.35:
                x -= ln2
                k += 1
            p = 1.0 + x * (1.0 + x * (0.5 + x * ((1.0 / 6.0) + x * ((1.0 / 24.0) + x * ((1.0 / 120.0) + x * ((1.0 / 720.0) + x * ((1.0 / 5040.0) + x * (1.0 / 40320.0))))))))
            for _ in range(k):
                p *= 2.0
            return 1.0 / p if neg else p

        def ln_poly(x_in: float) -> float:
            ln2 = 0.6931471805599453
            x, k = x_in, 0
            while x > 1.4142135623730951:
                x *= 0.5
                k += 1
            while x < 0.7071067811865475:
                x *= 2.0
                k -= 1
            u = (x - 1.0) / (x + 1.0)
            u2 = u * u
            s = 1.0 + u2 * ((1.0 / 3.0) + u2 * ((1.0 / 5.0) + u2 * ((1.0 / 7.0) + u2 * ((1.0 / 9.0) + u2 * ((1.0 / 11.0) + u2 * (1.0 / 13.0))))))
            return 2.0 * u * s + k * ln2

        def cndf(x_in: float) -> float:
            ax = abs(x_in)
            k = 1.0 / (1.0 + 0.2316419 * ax)
            poly = k * (0.319381530 + k * (-0.356563782 + k * (1.781477937 + k * (-1.821255978 + k * 1.330274429))))
            pdf = 0.3989422804014327 * exp_poly(-0.5 * ax * ax)
            w = 1.0 - pdf * poly
            return 1.0 - w if x_in < 0.0 else w

        call_sum = put_sum = 0.0
        rng = 987654321
        for _ in range(250_000):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            s = 40.0 + (rng % 8000) * 0.01
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            k_strike = 40.0 + (rng % 8000) * 0.01
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            t_mat = 0.25 + (rng % 400) * 0.005
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            vol = 0.12 + (rng % 400) * 0.001
            vol_sqrt_t = vol * math.sqrt(t_mat)
            d1 = (ln_poly(s / k_strike) + (0.05 + 0.5 * vol * vol) * t_mat) / vol_sqrt_t
            d2 = d1 - vol_sqrt_t
            disc = exp_poly(-0.05 * t_mat)
            n_d1, n_d2 = cndf(d1), cndf(d2)
            call_sum += s * n_d1 - k_strike * disc * n_d2
            put_sum += k_strike * disc * (1.0 - n_d2) - s * (1.0 - n_d1)

        s1 = call_sum * 0.01
        s2 = put_sum * 0.01
        self.assertGreater(abs((s1 - math.floor(s1)) - 0.5), 0.05)
        self.assertGreater(abs((s2 - math.floor(s2)) - 0.5), 0.05)
        q1 = int(math.floor(s1 + 0.5))
        q2 = int(math.floor(s2 + 0.5))
        self.assertEqual(f"{q1}\n{q2}\n", (GOLDEN / "blackscholes_opt.txt").read_text())

    def test_mlkem_ntt_oracle(self) -> None:
        q, k_dim, rounds = 3329, 3, 800
        pow_z = [pow(17, i, q) for i in range(128)]
        zetas = [pow_z[int(f"{i:07b}"[::-1], 2)] for i in range(128)]

        def ntt_fwd(a: list[int]) -> None:
            k = 1
            length = 128
            while length >= 2:
                for start in range(0, 256, 2 * length):
                    z = zetas[k]
                    k += 1
                    for j in range(start, start + length):
                        t = (z * a[j + length]) % q
                        u = a[j]
                        a[j] = (u + t) % q
                        a[j + length] = (u - t) % q
                length >>= 1

        def ntt_inv(a: list[int]) -> None:
            k = 127
            length = 2
            while length <= 128:
                for start in range(0, 256, 2 * length):
                    z = zetas[k]
                    k -= 1
                    for j in range(start, start + length):
                        t = a[j]
                        a[j] = (t + a[j + length]) % q
                        a[j + length] = (z * (a[j + length] - t)) % q
                length <<= 1
            for j in range(256):
                a[j] = (a[j] * 3303) % q

        rng = 654321987
        mat_a = []
        for _ in range(k_dim * k_dim * 256):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            mat_a.append((rng >> 8) % q)

        coeff_sum = ck = 0
        for rd in range(rounds):
            vec_s = []
            vec_e = []
            for _ in range(k_dim * 256):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                vec_s.append((((rng >> 8) & 3) - ((rng >> 10) & 3)) % q)
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                vec_e.append((((rng >> 8) & 3) - ((rng >> 10) & 3)) % q)
            s_rows = [vec_s[r * 256 : (r + 1) * 256] for r in range(k_dim)]
            for r in range(k_dim):
                ntt_fwd(s_rows[r])
            vec_t: list[int] = []
            for r in range(k_dim):
                acc = [0] * 256
                for c in range(k_dim):
                    aoff = (r * k_dim + c) * 256
                    sr = s_rows[c]
                    for i in range(64):
                        z = zetas[64 + i]
                        i0 = i * 4
                        acc[i0] = (acc[i0] + mat_a[aoff + i0] * sr[i0] + ((mat_a[aoff + i0 + 1] * sr[i0 + 1]) % q) * z) % q
                        acc[i0 + 1] = (acc[i0 + 1] + mat_a[aoff + i0] * sr[i0 + 1] + mat_a[aoff + i0 + 1] * sr[i0]) % q
                        i1 = i0 + 2
                        acc[i1] = (acc[i1] + mat_a[aoff + i1] * sr[i1] + ((mat_a[aoff + i1 + 1] * sr[i1 + 1]) % q) * (q - z)) % q
                        acc[i1 + 1] = (acc[i1 + 1] + mat_a[aoff + i1] * sr[i1 + 1] + mat_a[aoff + i1 + 1] * sr[i1]) % q
                ntt_inv(acc)
                eoff = r * 256
                for i in range(256):
                    acc[i] = (acc[i] + vec_e[eoff + i]) % q
                vec_t.extend(acc)
            h = 0
            for i, v in enumerate(vec_t):
                coeff_sum += v
                if (i & 15) == 0:
                    h = (h * 131 + v) % MOD
            mat_a[(rd * 17) % (k_dim * k_dim * 256)] = (vec_t[0] + vec_t[255]) % q
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{coeff_sum}\n{ck}\n", (GOLDEN / "mlkem_ntt.txt").read_text())

    def test_related_post_gen_oracle(self) -> None:
        from bisect import bisect_right

        n_posts, n_tags = 4000, 96
        zipf_cdf = []
        w_sum = 0
        for t in range(n_tags):
            w_sum += 100000 // (t + 4)
            zipf_cdf.append(w_sum)

        post_tags: list[list[int]] = []
        tag_posts: list[list[int]] = [[] for _ in range(n_tags)]
        rng = 44882211
        for p in range(n_posts):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            nt = 3 + (rng % 4)
            tags: list[int] = []
            while len(tags) < nt:
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                cand = bisect_right(zipf_cdf, rng % w_sum)
                if cand not in tags:
                    tags.append(cand)
                    tag_posts[cand].append(p)
            post_tags.append(tags)

        counts = [0] * n_posts
        seen = [-1] * n_posts
        total_pairs = ck = 0
        for p in range(n_posts):
            touched = []
            for tg in post_tags[p]:
                for q in tag_posts[tg]:
                    if q != p:
                        if seen[q] != p:
                            seen[q] = p
                            counts[q] = 1
                            touched.append(q)
                        else:
                            counts[q] += 1
            touched.sort(key=lambda q: (-(counts[q]), q))
            top5 = touched[:5]
            total_pairs += len(top5)
            mults = (1, 3, 5, 7, 11)
            h = sum((q + 1) * counts[q] * mults[idx] for idx, q in enumerate(top5))
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{total_pairs}\n{ck}\n", (GOLDEN / "related_post_gen.txt").read_text())

    def test_raft_sim_oracle(self) -> None:
        n_nodes, n_ticks = 5, 24000
        role = [0] * n_nodes
        term = [0] * n_nodes
        voted_for = [-1] * n_nodes
        votes_got = [0] * n_nodes
        elec_timer = [5 + i * 3 for i in range(n_nodes)]
        commit_idx = [0] * n_nodes
        last_applied = [0] * n_nodes
        log_term: list[list[int]] = [[0] for _ in range(n_nodes)]
        log_cmd: list[list[int]] = [[0] for _ in range(n_nodes)]
        next_idx = [[1] * n_nodes for _ in range(n_nodes)]
        match_idx = [[0] * n_nodes for _ in range(n_nodes)]
        kv = [[0] * 64 for _ in range(n_nodes)]

        q_cap = 128
        msgs: list[list[int] | None] = [None] * q_cap

        def enqueue(mt: int, src: int, dst: int, mterm: int, ma: int, mb: int, mc: int, md: int, me: int, deliver: int) -> None:
            for s in range(q_cap):
                if msgs[s] is None:
                    msgs[s] = [mt, src, dst, mterm, ma, mb, mc, md, me, deliver]
                    return

        rng = 718293045
        total_committed = ck = 0
        cur_leader = -1

        for tick in range(n_ticks):
            isolated = [0] * n_nodes
            if 220 <= (tick % 500) < 280:
                epoch = tick // 500
                bad1 = (epoch * 2) % n_nodes
                isolated[bad1] = 1
                if (epoch & 1) == 0:
                    isolated[(bad1 + 1) % n_nodes] = 1

            if cur_leader != -1 and role[cur_leader] == 2 and isolated[cur_leader] == 0:
                if len(log_term[cur_leader]) - commit_idx[cur_leader] < 16:
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    op = rng % 3
                    key = (rng >> 8) & 63
                    val = 1 + ((rng >> 14) % 997)
                    cmd = op * 640000 + key * 10000 + val
                    idx = len(log_term[cur_leader])
                    log_term[cur_leader].append(term[cur_leader])
                    log_cmd[cur_leader].append(cmd)
                    match_idx[cur_leader][cur_leader] = idx

            for qi in range(q_cap):
                m = msgs[qi]
                if m is not None and m[9] <= tick:
                    msgs[qi] = None
                    mt, src, dst, mterm, ma, mb, mc, md, me, _ = m
                    if isolated[src] == 0 and isolated[dst] == 0:
                        if mterm > term[dst]:
                            term[dst] = mterm
                            role[dst] = 0
                            voted_for[dst] = -1
                            if dst == cur_leader:
                                cur_leader = -1
                        if mt == 0:
                            my_li = len(log_term[dst]) - 1
                            my_lt = log_term[dst][my_li]
                            up_to_date = (mb > my_lt) or (mb == my_lt and ma >= my_li)
                            granted = 0
                            if mterm >= term[dst] and (voted_for[dst] == -1 or voted_for[dst] == src) and up_to_date:
                                voted_for[dst] = src
                                elec_timer[dst] = 18 + ((dst * 3 + (tick & 7)) % 7)
                                granted = 1
                            enqueue(1, dst, src, term[dst], granted, 0, 0, 0, 0, tick + 1)
                        elif mt == 1:
                            if role[dst] == 1 and mterm == term[dst] and ma == 1:
                                votes_got[dst] += 1
                                if votes_got[dst] >= 3:
                                    role[dst] = 2
                                    cur_leader = dst
                                    for p in range(n_nodes):
                                        next_idx[dst][p] = len(log_term[dst])
                                        match_idx[dst][p] = (len(log_term[dst]) - 1) if p == dst else 0
                        elif mt == 2:
                            ok = 0
                            ack_idx = len(log_term[dst]) - 1
                            if mterm >= term[dst]:
                                role[dst] = 0
                                elec_timer[dst] = 12 + ((dst * 5 + (tick & 7)) % 8)
                                if ma < len(log_term[dst]) and log_term[dst][ma] == mb:
                                    ok = 1
                                    if mc > 0:
                                        ni = ma + 1
                                        del log_term[dst][ni:]
                                        del log_cmd[dst][ni:]
                                        log_term[dst].append(mc)
                                        log_cmd[dst].append(md)
                                        ack_idx = ni
                                    else:
                                        ack_idx = ma
                                    new_c = min(me, len(log_term[dst]) - 1)
                                    if new_c > commit_idx[dst]:
                                        commit_idx[dst] = new_c
                                elif ma < len(log_term[dst]):
                                    ack_idx = ma
                            enqueue(3, dst, src, term[dst], ok, ack_idx, 0, 0, 0, tick + 1)
                        else:
                            if role[dst] == 2 and mterm == term[dst]:
                                if ma == 1:
                                    if mb > match_idx[dst][src]:
                                        match_idx[dst][src] = mb
                                    if mb + 1 > next_idx[dst][src]:
                                        next_idx[dst][src] = mb + 1
                                    for nn in range(len(log_term[dst]) - 1, commit_idx[dst], -1):
                                        if log_term[dst][nn] == term[dst]:
                                            if sum(1 for p in range(n_nodes) if match_idx[dst][p] >= nn) >= 3:
                                                commit_idx[dst] = nn
                                                break
                                else:
                                    if 0 < mb < next_idx[dst][src]:
                                        next_idx[dst][src] = mb
                                    elif next_idx[dst][src] > 1:
                                        next_idx[dst][src] -= 1

            for nd in range(n_nodes):
                if role[nd] == 2:
                    for p in range(n_nodes):
                        if p != nd:
                            nx = next_idx[nd][p]
                            pi = nx - 1
                            pt = log_term[nd][pi]
                            et = log_term[nd][nx] if nx < len(log_term[nd]) else 0
                            ec = log_cmd[nd][nx] if nx < len(log_term[nd]) else 0
                            enqueue(2, nd, p, term[nd], pi, pt, et, ec, commit_idx[nd], tick + 1)
                else:
                    elec_timer[nd] -= 1
                    if elec_timer[nd] <= 0:
                        term[nd] += 1
                        role[nd] = 1
                        voted_for[nd] = nd
                        votes_got[nd] = 1
                        elec_timer[nd] = 25 + ((nd * 5 + (tick & 7)) % 9)
                        li = len(log_term[nd]) - 1
                        lt = log_term[nd][li]
                        for p in range(n_nodes):
                            if p != nd:
                                enqueue(0, nd, p, term[nd], li, lt, 0, 0, 0, tick + 1)

                while last_applied[nd] < commit_idx[nd]:
                    last_applied[nd] += 1
                    ai = last_applied[nd]
                    cmd = log_cmd[nd][ai]
                    op, rem = divmod(cmd, 640000)
                    key, val = divmod(rem, 10000)
                    if op == 0:
                        kv[nd][key] = val
                    elif op == 1:
                        kv[nd][key] = (kv[nd][key] + val) % 1000000
                    else:
                        kv[nd][key] ^= val
                    total_committed += 1
                    ck = (ck * 31 + nd * 7 + ai + kv[nd][key]) % MOD
        self.assertEqual(f"{total_committed}\n{ck}\n", (GOLDEN / "raft_sim.txt").read_text())

    def test_onebrc_parallel_oracle(self) -> None:
        n_chunks, rows, n_st = 64, 49152, 128

        def fmt_and_parse(sid: int, t_val: int) -> tuple[int, int]:
            neg = t_val < 0
            tv = -t_val if neg else t_val
            s = f"S{sid:03d};{'-' if neg else ''}{tv // 10}.{tv % 10}\n".encode("ascii")
            semi = s.index(59)
            psid = int(s[1:semi])
            val_b = s[semi + 1 : -1]
            is_neg = val_b[0] == 45
            digits = val_b[1:] if is_neg else val_b
            ptemp = int(digits.replace(b".", b""))
            return psid, (-ptemp if is_neg else ptemp)

        # Explicitly verify ASCII line formatting & byte parsing equivalence on chunk 0
        slot_hash = [0] * n_chunks
        for tid in range(n_chunks):
            st_min = [99999] * n_st
            st_max = [-99999] * n_st
            st_sum = [0] * n_st
            st_cnt = [0] * n_st
            rng = (tid + 1) * 1000003 + 77777
            for r in range(rows):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                sid = (rng >> 8) & 127
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                t_val = (rng % 999) - 499
                if tid == 0 and (r & 127) == 0:
                    self.assertEqual(fmt_and_parse(sid, t_val), (sid, t_val))
                if t_val < st_min[sid]:
                    st_min[sid] = t_val
                if t_val > st_max[sid]:
                    st_max[sid] = t_val
                st_sum[sid] += t_val
                st_cnt[sid] += 1
            lh = tid + 1
            for s in range(n_st):
                if st_cnt[s] > 0:
                    lh = (lh * 131 + (st_min[s] % MOD) + (st_sum[s] % MOD) * 3 + (st_max[s] % MOD) * 7 + st_cnt[s] * 13) % MOD
            slot_hash[tid] = lh
        ck = 0
        for h in slot_hash:
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{n_chunks * rows}\n{ck}\n", (GOLDEN / "onebrc_parallel.txt").read_text())

    def test_resp_kv_concurrent_oracle(self) -> None:
        n_batches, n_cmds, ht_cap = 64, 20480, 1024

        def fnv_key(bs: bytes) -> int:
            kh = 2166136261
            for b in bs:
                kh = ((kh ^ b) * 16777619) & 0x7FFFFFFF
            return kh

        key_hashes = [fnv_key(f"K{k:03d}".encode("ascii")) for k in range(512)]

        def encode_and_parse_resp(op: int, kid: int, val: int) -> tuple[int, int, int]:
            kstr = f"K{kid:03d}"
            if op == 0:
                wire = f"*3\r\n$3\r\nSET\r\n$4\r\n{kstr}\r\n$5\r\n{val:05d}\r\n".encode("ascii")
            elif op == 1:
                wire = f"*2\r\n$3\r\nGET\r\n$4\r\n{kstr}\r\n".encode("ascii")
            elif op == 2:
                wire = f"*2\r\n$4\r\nINCR\r\n$4\r\n{kstr}\r\n".encode("ascii")
            else:
                wire = f"*2\r\n$3\r\nDEL\r\n$4\r\n{kstr}\r\n".encode("ascii")
            lines = wire.split(b"\r\n")
            argc = int(lines[0][1:])
            cmd_c0 = lines[2][0]
            kh = fnv_key(lines[4])
            pval = int(lines[6]) if argc == 3 else 0
            return cmd_c0, kh, pval

        slot_hash = [0] * n_batches
        for tid in range(n_batches):
            ht_state = [0] * ht_cap
            ht_key = [0] * ht_cap
            ht_val = [0] * ht_cap
            rng = (tid + 1) * 1000003 + 314159
            lh = tid + 1
            for ci in range(n_cmds):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                op = (rng >> 8) & 3
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                kid = (rng >> 8) & 511
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                val = (rng >> 8) % 100000
                kh = key_hashes[kid]
                if tid == 0 and (ci & 63) == 0:
                    expected_c0 = (83, 71, 73, 68)[op]
                    self.assertEqual(encode_and_parse_resp(op, kid, val), (expected_c0, kh, val if op == 0 else 0))

                slot = kh & 1023
                first_tomb = -1
                found = -1
                for _ in range(ht_cap):
                    st = ht_state[slot]
                    if st == 0:
                        break
                    elif st == 2:
                        if first_tomb == -1:
                            first_tomb = slot
                    elif ht_key[slot] == kh:
                        found = slot
                        break
                    slot = (slot + 1) & 1023

                if op == 0:
                    dst = found if found != -1 else (first_tomb if first_tomb != -1 else slot)
                    ht_state[dst] = 1
                    ht_key[dst] = kh
                    ht_val[dst] = val
                    resp_bytes = b"+OK\r\n"
                elif op == 1:
                    if found == -1:
                        resp_bytes = b"$-1\r\n"
                    else:
                        s_v = str(ht_val[found]).encode("ascii")
                        resp_bytes = b"$" + str(len(s_v)).encode("ascii") + b"\r\n" + s_v + b"\r\n"
                elif op == 2:
                    if found == -1:
                        dst = first_tomb if first_tomb != -1 else slot
                        ht_state[dst] = 1
                        ht_key[dst] = kh
                        ht_val[dst] = 0
                    else:
                        dst = found
                    ht_val[dst] += 1
                    resp_bytes = b":" + str(ht_val[dst]).encode("ascii") + b"\r\n"
                else:
                    deleted = 0
                    if found != -1:
                        ht_state[found] = 2
                        deleted = 1
                    resp_bytes = b":" + (b"1" if deleted else b"0") + b"\r\n"

                rh = len(resp_bytes)
                for b in resp_bytes:
                    rh = (rh * 37 + b) % MOD
                lh = (lh * 131 + rh) % MOD
            slot_hash[tid] = lh
        ck = 0
        for h in slot_hash:
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{n_batches * n_cmds}\n{ck}\n", (GOLDEN / "resp_kv_concurrent.txt").read_text())


if __name__ == "__main__":
    unittest.main()
