"""Independent goldens and registry contract checks for Batch J (bioinformatics, FM-index, R-tree, LPM, RS-FEC, flexbox, markdown, chess) benchmarks."""
from __future__ import annotations

import ast
import heapq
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

BATCH_J_SPECS: dict[str, tuple[tuple[str, ...], str]] = {
    "smith_waterman": (suite.CORE, "algo"),
    "bwt_fm_index": (suite.CORE, "algo"),
    "rtree_geospatial": (suite.CORE, "storage"),
    "ip_radix_lpm": (suite.CORE, "systems"),
    "reed_solomon_gf256": (suite.CORE, "systems"),
    "flexbox_layout": (suite.CORE, "graphics"),
    "markdown_render": (suite.CORE, "string"),
    "chess_alphabeta": (suite.CORE, "algo"),
}


def trunc_div(a: int, b: int) -> int:
    if (a >= 0) == (b >= 0):
        return abs(a) // abs(b)
    return -(abs(a) // abs(b))


class TestBatchJRegistryAndGoldens(unittest.TestCase):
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

        for name, (langs, cat) in BATCH_J_SPECS.items():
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

    def test_smith_waterman_oracle(self) -> None:
        n_pairs, seq_len = 120, 256
        match_s, mismatch_s, gap_open, gap_ext = 3, -2, -5, -1
        rng = 192837465
        total_best = 0
        ck = 0
        for _ in range(n_pairs):
            seq_a = [0] * seq_len
            seq_b = [0] * seq_len
            for i in range(seq_len):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                b = (rng >> 8) & 3
                seq_a[i] = b
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                if (rng % 5) == 0:
                    seq_b[i] = (b + 1 + ((rng >> 4) % 3)) & 3
                else:
                    seq_b[i] = b
            h_prev = [0] * (seq_len + 1)
            e_row = [-1000000] * (seq_len + 1)
            best_score = best_end_i = best_end_j = 0
            for r in range(1, seq_len + 1):
                ai = seq_a[r - 1]
                h_curr = [0] * (seq_len + 1)
                f = -1000000
                for c in range(1, seq_len + 1):
                    sub = match_s if ai == seq_b[c - 1] else mismatch_s
                    e1 = h_prev[c] + gap_open
                    e2 = e_row[c] + gap_ext
                    ev = e1 if e1 >= e2 else e2
                    e_row[c] = ev
                    f1 = h_curr[c - 1] + gap_open
                    f2 = f + gap_ext
                    f = f1 if f1 >= f2 else f2
                    hv = h_prev[c - 1] + sub
                    if ev > hv:
                        hv = ev
                    if f > hv:
                        hv = f
                    if hv < 0:
                        hv = 0
                    h_curr[c] = hv
                    if hv > best_score:
                        best_score = hv
                        best_end_i = r
                        best_end_j = c
                h_prev = h_curr
            total_best += best_score
            ck = (ck * 31 + best_score * 17 + best_end_i * 7 + best_end_j) % MOD
        self.assertEqual(f"{total_best}\n{ck}\n", (GOLDEN / "smith_waterman.txt").read_text())

    def test_bwt_fm_index_oracle(self) -> None:
        n, n_queries = 16384, 40000
        text = []
        rng = 112233445
        for i in range(n - 1):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            if (i & 31) < 16:
                text.append(1 + (((i >> 1) + (rng & 1)) & 3))
            else:
                text.append(1 + ((rng >> 8) & 3))
        text.append(0)

        sa = list(range(n))
        rk = text[:]
        tmp_sa = [0] * n
        tmp_rk = [0] * n
        cnt = [0] * n
        k = 1
        alpha = 5
        while k < n:
            p = 0
            for i in range(n - k, n):
                tmp_sa[p] = i
                p += 1
            for i in range(n):
                if sa[i] >= k:
                    tmp_sa[p] = sa[i] - k
                    p += 1
            for i in range(alpha):
                cnt[i] = 0
            for i in range(n):
                cnt[rk[tmp_sa[i]]] += 1
            for i in range(1, alpha):
                cnt[i] += cnt[i - 1]
            for i in range(n - 1, -1, -1):
                s = tmp_sa[i]
                c = rk[s]
                cnt[c] -= 1
                sa[cnt[c]] = s
            tmp_rk[sa[0]] = 0
            classes = 1
            for i in range(1, n):
                cur, prev = sa[i], sa[i - 1]
                cur2 = rk[cur + k] if cur + k < n else -1
                prev2 = rk[prev + k] if prev + k < n else -1
                if rk[cur] != rk[prev] or cur2 != prev2:
                    classes += 1
                tmp_rk[cur] = classes - 1
            rk[:] = tmp_rk
            alpha = classes
            if alpha == n:
                break
            k *= 2

        bwt = [text[n - 1] if s == 0 else text[s - 1] for s in sa]
        c_tbl = [0] * 6
        for ch in bwt:
            c_tbl[ch + 1] += 1
        for i in range(1, 6):
            c_tbl[i] += c_tbl[i - 1]

        occ = [[0] * 5 for _ in range((n >> 6) + 1)]
        running = [0] * 5
        for i in range(n):
            if (i & 63) == 0:
                occ[i >> 6] = running[:]
            running[bwt[i]] += 1
        occ[n >> 6] = running[:]

        total_matches = 0
        ck = 0
        pat = [0] * 16
        for qi in range(n_queries):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            plen = 8 + ((rng >> 8) % 9)
            if (qi & 3) != 0:
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                start = rng % (n - 1 - plen)
                for i in range(plen):
                    pat[i] = text[start + i]
                if (qi & 7) == 0:
                    pat[plen // 2] = 1 + ((pat[plen // 2] + 1) & 3)
            else:
                for i in range(plen):
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    pat[i] = 1 + ((rng >> 8) & 3)

            lo, hi = 0, n
            pi = plen - 1
            while pi >= 0 and lo < hi:
                ch = pat[pi]
                cnt_l = occ[lo >> 6][ch]
                for idx in range(lo & ~63, lo):
                    if bwt[idx] == ch:
                        cnt_l += 1
                cnt_h = occ[hi >> 6][ch]
                for idx in range(hi & ~63, hi):
                    if bwt[idx] == ch:
                        cnt_h += 1
                lo = c_tbl[ch] + cnt_l
                hi = c_tbl[ch] + cnt_h
                pi -= 1
            matches = hi - lo
            if matches > 0:
                total_matches += matches
                ck = (ck * 31 + matches * 17 + sa[lo]) % MOD
            else:
                ck = (ck * 31 + 1) % MOD
        self.assertEqual(f"{total_matches}\n{ck}\n", (GOLDEN / "bwt_fm_index.txt").read_text())

    def test_rtree_geospatial_oracle(self) -> None:
        n_boxes, max_nodes = 10000, 4096
        bx1, by1, bx2, by2 = [], [], [], []
        rng = 33445566
        for _ in range(n_boxes):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            x = rng % 100000
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            y = rng % 100000
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            w = 10 + (rng % 400)
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            h = 10 + (rng % 400)
            bx1.append(x)
            by1.append(y)
            bx2.append(x + w)
            by2.append(y + h)

        is_leaf = [0] * max_nodes
        is_leaf[0] = 1
        parent = [-1] * max_nodes
        nx1 = [0] * max_nodes
        ny1 = [0] * max_nodes
        nx2 = [0] * max_nodes
        ny2 = [0] * max_nodes
        children: list[list[int]] = [[] for _ in range(max_nodes)]
        n_nodes = 1
        root = 0

        def rect_area(ax1: int, ay1: int, ax2: int, ay2: int) -> int:
            return (ax2 - ax1) * (ay2 - ay1)

        def recompute(node: int) -> None:
            ch_list = children[node]
            if not ch_list:
                return
            if is_leaf[node]:
                nx1[node] = min(bx1[c] for c in ch_list)
                ny1[node] = min(by1[c] for c in ch_list)
                nx2[node] = max(bx2[c] for c in ch_list)
                ny2[node] = max(by2[c] for c in ch_list)
            else:
                nx1[node] = min(nx1[c] for c in ch_list)
                ny1[node] = min(ny1[c] for c in ch_list)
                nx2[node] = max(nx2[c] for c in ch_list)
                ny2[node] = max(ny2[c] for c in ch_list)

        def split_node(node: int, extra: int) -> int:
            nonlocal n_nodes
            lf = is_leaf[node]
            items = children[node][:] + [extra]
            if lf:
                rects = [(bx1[c], by1[c], bx2[c], by2[c]) for c in items]
            else:
                rects = [(nx1[c], ny1[c], nx2[c], ny2[c]) for c in items]
            s1, s2, worst = 0, 1, -10**12
            for i in range(17):
                ai = rect_area(*rects[i])
                x1i, y1i, x2i, y2i = rects[i]
                for j in range(i + 1, 17):
                    x1j, y1j, x2j, y2j = rects[j]
                    waste = (
                        rect_area(min(x1i, x1j), min(y1i, y1j), max(x2i, x2j), max(y2i, y2j))
                        - ai
                        - rect_area(x1j, y1j, x2j, y2j)
                    )
                    if waste > worst:
                        worst, s1, s2 = waste, i, j
            new_node = n_nodes
            n_nodes += 1
            is_leaf[new_node] = lf
            parent[new_node] = parent[node]
            used = [False] * 17
            used[s1] = used[s2] = True
            children[node] = [items[s1]]
            children[new_node] = [items[s2]]
            g1x1, g1y1, g1x2, g1y2 = rects[s1]
            g2x1, g2y1, g2x2, g2y2 = rects[s2]
            if not lf:
                parent[items[s1]] = node
                parent[items[s2]] = new_node
            rem = 15
            while rem > 0:
                c1, c2 = len(children[node]), len(children[new_node])
                if c1 + rem == 4:
                    for i in range(17):
                        if not used[i]:
                            children[node].append(items[i])
                            if not lf:
                                parent[items[i]] = node
                    break
                if c2 + rem == 4:
                    for i in range(17):
                        if not used[i]:
                            children[new_node].append(items[i])
                            if not lf:
                                parent[items[i]] = new_node
                    break
                a1, a2 = rect_area(g1x1, g1y1, g1x2, g1y2), rect_area(g2x1, g2y1, g2x2, g2y2)
                best_i, best_diff, best_grp = -1, -1, 1
                for i in range(17):
                    if not used[i]:
                        rx1, ry1, rx2, ry2 = rects[i]
                        d1 = rect_area(min(g1x1, rx1), min(g1y1, ry1), max(g1x2, rx2), max(g1y2, ry2)) - a1
                        d2 = rect_area(min(g2x1, rx1), min(g2y1, ry1), max(g2x2, rx2), max(g2y2, ry2)) - a2
                        diff = abs(d1 - d2)
                        if diff > best_diff:
                            best_diff = diff
                            best_i = i
                            if d1 < d2 or (d1 == d2 and (a1 < a2 or (a1 == a2 and c1 <= c2))):
                                best_grp = 1
                            else:
                                best_grp = 2
                used[best_i] = True
                rem -= 1
                rx1, ry1, rx2, ry2 = rects[best_i]
                if best_grp == 1:
                    children[node].append(items[best_i])
                    if not lf:
                        parent[items[best_i]] = node
                    g1x1, g1y1, g1x2, g1y2 = min(g1x1, rx1), min(g1y1, ry1), max(g1x2, rx2), max(g1y2, ry2)
                else:
                    children[new_node].append(items[best_i])
                    if not lf:
                        parent[items[best_i]] = new_node
                    g2x1, g2y1, g2x2, g2y2 = min(g2x1, rx1), min(g2y1, ry1), max(g2x2, rx2), max(g2y2, ry2)
            recompute(node)
            recompute(new_node)
            return new_node

        for bi in range(n_boxes):
            rx1, ry1, rx2, ry2 = bx1[bi], by1[bi], bx2[bi], by2[bi]
            cur = root
            while is_leaf[cur] == 0:
                best_c, best_enl, best_area = children[cur][0], 9 * 10**15, 9 * 10**15
                for ch in children[cur]:
                    ca = rect_area(nx1[ch], ny1[ch], nx2[ch], ny2[ch])
                    enl = rect_area(min(nx1[ch], rx1), min(ny1[ch], ry1), max(nx2[ch], rx2), max(ny2[ch], ry2)) - ca
                    if enl < best_enl or (enl == best_enl and ca < best_area):
                        best_enl, best_area, best_c = enl, ca, ch
                cur = best_c
            ins_node, ins_item = cur, bi
            while True:
                if len(children[ins_node]) < 16:
                    children[ins_node].append(ins_item)
                    if is_leaf[ins_node] == 0:
                        parent[ins_item] = ins_node
                    recompute(ins_node)
                    break
                sib = split_node(ins_node, ins_item)
                par = parent[ins_node]
                if par == -1:
                    new_root = n_nodes
                    n_nodes += 1
                    is_leaf[new_root] = 0
                    parent[new_root] = -1
                    children[new_root] = [ins_node, sib]
                    parent[ins_node] = new_root
                    parent[sib] = new_root
                    recompute(new_root)
                    root = new_root
                    break
                recompute(par)
                ins_node, ins_item = par, sib
            anc = parent[cur]
            while anc != -1:
                recompute(anc)
                anc = parent[anc]

        total_hits = 0
        ck = 0
        for _ in range(6000):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            qx1 = rng % 99000
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            qy1 = rng % 99000
            qx2 = qx1 + 1200 + ((rng >> 8) % 800)
            qy2 = qy1 + 1200 + ((rng >> 12) % 800)
            stk = [root]
            hits = h = 0
            while stk:
                nd = stk.pop()
                if is_leaf[nd]:
                    for cid in children[nd]:
                        if bx1[cid] <= qx2 and bx2[cid] >= qx1 and by1[cid] <= qy2 and by2[cid] >= qy1:
                            hits += 1
                            h = (h + cid + 1) % MOD
                else:
                    for ch in children[nd]:
                        if nx1[ch] <= qx2 and nx2[ch] >= qx1 and ny1[ch] <= qy2 and ny2[ch] >= qy1:
                            stk.append(ch)
            total_hits += hits
            ck = (ck * 31 + hits * 13 + h) % MOD

        def box_dist_sq(px: int, py: int, ax1: int, ay1: int, ax2: int, ay2: int) -> int:
            dx = ax1 - px if px < ax1 else (px - ax2 if px > ax2 else 0)
            dy = ay1 - py if py < ay1 else (py - ay2 if py > ay2 else 0)
            return dx * dx + dy * dy

        for _ in range(3000):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            px = rng % 100000
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            py = rng % 100000
            pq = [(box_dist_sq(px, py, nx1[root], ny1[root], nx2[root], ny2[root]), 0, root)]
            found_k = 0
            while pq and found_k < 4:
                cd, neg_leaf, cid = heapq.heappop(pq)
                if neg_leaf == -1:
                    found_k += 1
                    total_hits += 1
                    ck = (ck * 31 + cid + (cd & 65535)) % MOD
                else:
                    lf = is_leaf[cid]
                    for ch in children[cid]:
                        if lf:
                            nd = box_dist_sq(px, py, bx1[ch], by1[ch], bx2[ch], by2[ch])
                        else:
                            nd = box_dist_sq(px, py, nx1[ch], ny1[ch], nx2[ch], ny2[ch])
                        heapq.heappush(pq, (nd, -lf, ch))
        self.assertEqual(f"{total_hits}\n{ck}\n", (GOLDEN / "rtree_geospatial.txt").read_text())

    def test_ip_radix_lpm_oracle(self) -> None:
        n_prefixes, n_lookups = 16384, 400000
        ch0 = [-1] * 262144
        ch1 = [-1] * 262144
        nhop = [-1] * 262144
        n_nodes = 1
        rng = 77553311
        for pi in range(n_prefixes):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            hi = rng & 65535
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            lo = rng & 65535
            ip = (hi << 16) | lo
            plen = 8 + ((rng >> 16) % 25)
            hop = 1 + (pi & 1023)
            cur = 0
            for b in range(31, 31 - plen, -1):
                if ((ip >> b) & 1) == 0:
                    if ch0[cur] == -1:
                        ch0[cur] = n_nodes
                        n_nodes += 1
                    cur = ch0[cur]
                else:
                    if ch1[cur] == -1:
                        ch1[cur] = n_nodes
                        n_nodes += 1
                    cur = ch1[cur]
            nhop[cur] = hop

        matched = 0
        ck = 0
        for li in range(n_lookups):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            hi = rng & 65535
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            lo = rng & 65535
            ip = (hi << 16) | lo
            if (li % 100) == 0:
                plen = 12 + ((rng >> 16) % 17)
                hop = 1025 + ((li // 100) & 511)
                cur = 0
                for b in range(31, 31 - plen, -1):
                    if ((ip >> b) & 1) == 0:
                        if ch0[cur] == -1:
                            ch0[cur] = n_nodes
                            n_nodes += 1
                        cur = ch0[cur]
                    else:
                        if ch1[cur] == -1:
                            ch1[cur] = n_nodes
                            n_nodes += 1
                        cur = ch1[cur]
                nhop[cur] = hop
            cur = 0
            best_hop = -1
            for b in range(31, -1, -1):
                if cur == -1:
                    break
                if nhop[cur] != -1:
                    best_hop = nhop[cur]
                cur = ch0[cur] if ((ip >> b) & 1) == 0 else ch1[cur]
            if cur != -1 and nhop[cur] != -1:
                best_hop = nhop[cur]
            if best_hop != -1:
                matched += 1
                ck = (ck * 31 + best_hop) % MOD
        self.assertEqual(f"{matched}\n{ck}\n", (GOLDEN / "ip_radix_lpm.txt").read_text())

    def test_reed_solomon_gf256_oracle(self) -> None:
        k, n, shard_sz, n_stripes = 10, 14, 2048, 64
        gf_exp = [0] * 512
        gf_log = [0] * 256
        x = 1
        for i in range(255):
            gf_exp[i] = gf_exp[i + 255] = x
            gf_log[x] = i
            x <<= 1
            if x >= 256:
                x ^= 285

        def gf_mul(a: int, b: int) -> int:
            return 0 if a == 0 or b == 0 else gf_exp[gf_log[a] + gf_log[b]]

        enc_mat = [[0] * k for _ in range(n)]
        for r in range(k):
            enc_mat[r][r] = 1
        for r in range(4):
            for c in range(k):
                enc_mat[k + r][c] = gf_exp[255 - gf_log[r ^ (4 + c)]]

        rng = 246813579
        reconstructed_bytes = 0
        ck = 0
        for stripe in range(n_stripes):
            data = [0] * (k * shard_sz)
            shards = [0] * (n * shard_sz)
            for i in range(k * shard_sz):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                v = (rng >> 8) & 255
                data[i] = shards[i] = v
            for p in range(4):
                dst_off = (k + p) * shard_sz
                for c in range(k):
                    coef = enc_mat[k + p][c]
                    if coef:
                        lc = gf_log[coef]
                        src_off = c * shard_sz
                        for i in range(shard_sz):
                            d = data[src_off + i]
                            if d:
                                shards[dst_off + i] ^= gf_exp[lc + gf_log[d]]
            drop_start = (stripe * 3) % n
            dropped = {(drop_start + d) % n for d in range(4)}
            surv = [i for i in range(n) if i not in dropped]
            sub_mat = [enc_mat[surv[r]][:] for r in range(k)]
            inv_mat = [[1 if r == c else 0 for c in range(k)] for r in range(k)]
            for col in range(k):
                piv = col
                while piv < k and sub_mat[piv][col] == 0:
                    piv += 1
                if piv != col:
                    sub_mat[col], sub_mat[piv] = sub_mat[piv], sub_mat[col]
                    inv_mat[col], inv_mat[piv] = inv_mat[piv], inv_mat[col]
                inv_p = gf_exp[255 - gf_log[sub_mat[col][col]]]
                for c in range(k):
                    sub_mat[col][c] = gf_mul(sub_mat[col][c], inv_p)
                    inv_mat[col][c] = gf_mul(inv_mat[col][c], inv_p)
                for r in range(k):
                    if r != col and sub_mat[r][col] != 0:
                        fac = sub_mat[r][col]
                        for c in range(k):
                            sub_mat[r][c] ^= gf_mul(fac, sub_mat[col][c])
                            inv_mat[r][c] ^= gf_mul(fac, inv_mat[col][c])
            rec = [0] * (k * shard_sz)
            for r in range(k):
                dst_off = r * shard_sz
                for c in range(k):
                    coef = inv_mat[r][c]
                    if coef:
                        lc = gf_log[coef]
                        src_off = surv[c] * shard_sz
                        for i in range(shard_sz):
                            sv = shards[src_off + i]
                            if sv:
                                rec[dst_off + i] ^= gf_exp[lc + gf_log[sv]]
            self.assertEqual(rec, data)
            h = 0
            for i in range(0, k * shard_sz, 32):
                h = (h * 131 + rec[i]) % MOD
            reconstructed_bytes += k * shard_sz
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{reconstructed_bytes}\n{ck}\n", (GOLDEN / "reed_solomon_gf256.txt").read_text())

    def test_flexbox_layout_oracle(self) -> None:
        n, frames = 1024, 480
        fdir = [0] * n
        wrap = [0] * n
        grow = [0] * n
        shrink = [256] * n
        basis = [-1] * n
        min_w = [0] * n
        max_w = [1000000] * n
        min_h = [0] * n
        max_h = [1000000] * n
        pad = [0] * n
        gap = [0] * n
        pref_w = [0] * n
        pref_h = [0] * n
        first_ch = [-1] * n
        next_sib = [-1] * n
        last_ch = [-1] * n
        for i in range(1, n):
            p = (i - 1) // 5
            if first_ch[p] == -1:
                first_ch[p] = i
            else:
                next_sib[last_ch[p]] = i
            last_ch[p] = i

        rng = 55119933
        for i in range(n):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            fdir[i] = rng & 1
            if (i % 7) == 0:
                wrap[i] = 1
            grow[i] = ((rng >> 2) & 3) * 128
            shrink[i] = 128 + ((rng >> 4) & 3) * 64
            if (rng & 7) == 0:
                basis[i] = (20 + ((rng >> 8) % 80)) * 256
            pad[i] = (2 + (i & 3) * 2) * 256
            gap[i] = (2 + ((i >> 2) & 3)) * 256
            min_w[i] = min_h[i] = 8 * 256
            max_w[i] = max_h[i] = 2000 * 256
            if first_ch[i] == -1:
                pref_w[i] = (24 + ((rng >> 6) % 96)) * 256
                pref_h[i] = (16 + ((rng >> 10) % 48)) * 256

        pre_order = []
        q = [0]
        for u in q:
            pre_order.append(u)
            ch = first_ch[u]
            while ch != -1:
                q.append(ch)
                ch = next_sib[ch]
        post_order = pre_order[::-1]

        meas_w = [0] * n
        meas_h = [0] * n
        out_x = [0] * n
        out_y = [0] * n
        out_w = [0] * n
        out_h = [0] * n

        def clamp_v(v: int, lo: int, hi: int) -> int:
            return lo if v < lo else (hi if v > hi else v)

        total_laid_out = 0
        ck = 0
        for fr in range(frames):
            out_x[0] = out_y[0] = 0
            out_w[0] = (800 + (fr % 60) * 12) * 256
            out_h[0] = (600 + (fr % 40) * 8) * 256
            for k in range(32):
                lid = 256 + ((fr * 29 + k * 23) % (n - 256))
                if first_ch[lid] == -1:
                    pref_w[lid] = (20 + ((fr + k * 7) % 100)) * 256

            for u in post_order:
                fc = first_ch[u]
                if fc == -1:
                    meas_w[u] = clamp_v(pref_w[u], min_w[u], max_w[u])
                    meas_h[u] = clamp_v(pref_h[u], min_h[u], max_h[u])
                else:
                    is_row = fdir[u] == 0
                    g = gap[u]
                    p2 = pad[u] * 2
                    main_sum = cross_max = cnt = 0
                    ch = fc
                    while ch != -1:
                        cw, ch_h = meas_w[ch], meas_h[ch]
                        if is_row:
                            main_sum += cw
                            if ch_h > cross_max:
                                cross_max = ch_h
                        else:
                            main_sum += ch_h
                            if cw > cross_max:
                                cross_max = cw
                        cnt += 1
                        ch = next_sib[ch]
                    if cnt > 1:
                        main_sum += g * (cnt - 1)
                    rw = main_sum + p2 if is_row else cross_max + p2
                    rh = cross_max + p2 if is_row else main_sum + p2
                    if pref_w[u] > 0:
                        rw = pref_w[u]
                    if pref_h[u] > 0:
                        rh = pref_h[u]
                    meas_w[u] = clamp_v(rw, min_w[u], max_w[u])
                    meas_h[u] = clamp_v(rh, min_h[u], max_h[u])

            for u in pre_order:
                fc = first_ch[u]
                if fc == -1:
                    continue
                is_row = fdir[u] == 0
                do_wrap = wrap[u] == 1
                pd = pad[u]
                g = gap[u]
                inner_w = max(0, out_w[u] - pd * 2)
                inner_h = max(0, out_h[u] - pd * 2)
                avail_main, avail_cross = (inner_w, inner_h) if is_row else (inner_h, inner_w)
                chs = []
                bases = []
                ch = fc
                while ch != -1:
                    chs.append(ch)
                    b = basis[ch]
                    if b < 0:
                        b = meas_w[ch] if is_row else meas_h[ch]
                    bases.append(b)
                    ch = next_sib[ch]
                cnt = len(chs)
                line_start = 0
                cross_cursor = pd
                while line_start < cnt:
                    line_end = line_start + 1
                    used_main = bases[line_start]
                    if do_wrap:
                        while line_end < cnt and used_main + g + bases[line_end] <= avail_main:
                            used_main += g + bases[line_end]
                            line_end += 1
                    else:
                        while line_end < cnt:
                            used_main += g + bases[line_end]
                            line_end += 1
                    free_space = avail_main - used_main
                    sum_grow = sum(grow[chs[k]] for k in range(line_start, line_end))
                    sum_shrink_w = sum(shrink[chs[k]] * bases[k] for k in range(line_start, line_end))
                    main_cursor = pd
                    line_cross = 0
                    for k in range(line_start, line_end):
                        cid = chs[k]
                        sz = bases[k]
                        if free_space > 0 and sum_grow > 0 and grow[cid] > 0:
                            sz += trunc_div(free_space * grow[cid], sum_grow)
                        elif free_space < 0 and sum_shrink_w > 0 and shrink[cid] > 0:
                            sz += trunc_div(free_space * shrink[cid] * bases[k], sum_shrink_w)
                            if sz < 0:
                                sz = 0
                        if is_row:
                            cw = clamp_v(sz, min_w[cid], max_w[cid])
                            raw_h = avail_cross if (not do_wrap and pref_h[cid] == 0) else meas_h[cid]
                            ch_h = clamp_v(raw_h, min_h[cid], max_h[cid])
                            out_x[cid] = out_x[u] + main_cursor
                            out_y[cid] = out_y[u] + cross_cursor
                            main_cursor += cw + g
                            if ch_h > line_cross:
                                line_cross = ch_h
                        else:
                            ch_h = clamp_v(sz, min_h[cid], max_h[cid])
                            raw_w = avail_cross if (not do_wrap and pref_w[cid] == 0) else meas_w[cid]
                            cw = clamp_v(raw_w, min_w[cid], max_w[cid])
                            out_x[cid] = out_x[u] + cross_cursor
                            out_y[cid] = out_y[u] + main_cursor
                            main_cursor += ch_h + g
                            if cw > line_cross:
                                line_cross = cw
                        out_w[cid] = cw
                        out_h[cid] = ch_h
                    cross_cursor += line_cross + g
                    line_start = line_end
            total_laid_out += n
            h = 0
            for i in range(n):
                h = (h * 33 + (out_x[i] >> 8) + (out_y[i] >> 8) * 3 + (out_w[i] >> 8) * 7 + (out_h[i] >> 8) * 11) % MOD
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{total_laid_out}\n{ck}\n", (GOLDEN / "flexbox_layout.txt").read_text())

    def test_markdown_render_oracle(self) -> None:
        chunk = (
            "# Section Heading & Overview\n\n"
            "This paragraph has **bold text**, *italic emphasis*, `inline_code <T>`, and [docs](https://xulang.org/docs?a=1&b=2).\n"
            "> Quote with **strong** & \"escaped\" characters <tag>.\n\n"
            "- First list item with `x < y`\n"
            "- Second list item with *italic* and [link](https://example.com)\n"
            "- Third item with normal prose & numbers 12345\n\n"
            "---\n\n"
            "```\nfn sample(x int) int {\n    if x < 10 && x > 0 { << x * 2 }\n    << 0\n}\n```\n\n"
            "## Subsection Details\n"
            "Another line with *multiple* **inline** `tokens` & symbols <>\".\n\n"
        ).encode("ascii")
        doc = bytearray()
        while len(doc) < 32768:
            take = min(len(chunk), 32768 - len(doc))
            doc.extend(chunk[:take])
        dlen = len(doc)

        def esc(bs: bytes) -> str:
            return (
                bs.decode("ascii")
                .replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace('"', "&quot;")
            )

        def emit_inline(s: bytes) -> str:
            res = []
            i = 0
            end_p = len(s)
            while i < end_p:
                b = s[i]
                if b == 96:
                    j = s.find(b"`", i + 1)
                    if j != -1:
                        res.append("<code>" + esc(s[i + 1 : j]) + "</code>")
                        i = j + 1
                    else:
                        res.append(esc(s[i : i + 1]))
                        i += 1
                elif b == 42 and i + 1 < end_p and s[i + 1] == 42:
                    j = s.find(b"**", i + 2)
                    if j != -1:
                        res.append("<strong>" + esc(s[i + 2 : j]) + "</strong>")
                        i = j + 2
                    else:
                        res.append(esc(s[i : i + 1]))
                        i += 1
                elif b == 42:
                    j = s.find(b"*", i + 1)
                    if j != -1:
                        res.append("<em>" + esc(s[i + 1 : j]) + "</em>")
                        i = j + 1
                    else:
                        res.append(esc(s[i : i + 1]))
                        i += 1
                elif b == 91:
                    rb = s.find(b"]", i + 1)
                    if rb != -1 and rb + 2 < end_p and s[rb + 1] == 40:
                        rp = s.find(b")", rb + 2)
                        if rp != -1:
                            res.append(f'<a href="{esc(s[rb + 2 : rp])}">{esc(s[i + 1 : rb])}</a>')
                            i = rp + 1
                            continue
                    res.append(esc(s[i : i + 1]))
                    i += 1
                else:
                    res.append(esc(s[i : i + 1]))
                    i += 1
            return "".join(res)

        out = []
        pos = in_code = in_list = 0
        while pos < dlen:
            eol = doc.find(b"\n", pos)
            if eol == -1:
                eol = dlen
            line = bytes(doc[pos:eol])
            llen = len(line)
            if in_code:
                if llen >= 3 and line[:3] == b"```":
                    out.append("</code></pre>\n")
                    in_code = 0
                else:
                    out.append(esc(line) + "\n")
            elif llen == 0:
                if in_list:
                    out.append("</ul>\n")
                    in_list = 0
            elif llen >= 3 and line[:3] == b"```":
                if in_list:
                    out.append("</ul>\n")
                    in_list = 0
                out.append("<pre><code>")
                in_code = 1
            elif line == b"---":
                if in_list:
                    out.append("</ul>\n")
                    in_list = 0
                out.append("<hr/>\n")
            elif line[0] == 35:
                if in_list:
                    out.append("</ul>\n")
                    in_list = 0
                lvl = 0
                while lvl < llen and line[lvl] == 35 and lvl < 6:
                    lvl += 1
                tbeg = lvl + 1 if lvl < llen and line[lvl] == 32 else lvl
                out.append(f"<h{lvl}>{emit_inline(line[tbeg:])}</h{lvl}>\n")
            elif line[:2] == b"> ":
                if in_list:
                    out.append("</ul>\n")
                    in_list = 0
                out.append(f"<blockquote>{emit_inline(line[2:])}</blockquote>\n")
            elif line[:2] == b"- ":
                if not in_list:
                    out.append("<ul>\n")
                    in_list = 1
                out.append(f"<li>{emit_inline(line[2:])}</li>\n")
            else:
                if in_list:
                    out.append("</ul>\n")
                    in_list = 0
                out.append(f"<p>{emit_inline(line)}</p>\n")
            pos = eol + 1 if eol < dlen else dlen
        if in_list:
            out.append("</ul>\n")
        if in_code:
            out.append("</code></pre>\n")

        rendered = "".join(out).encode("ascii")
        olen = len(rendered)
        h = olen
        for i in range(0, olen, 8):
            h = (h * 131 + rendered[i]) % MOD
        total_html = olen * 40
        ck = 0
        for _ in range(40):
            ck = (ck * 31 + h) % MOD
        self.assertEqual(f"{total_html}\n{ck}\n", (GOLDEN / "markdown_render.txt").read_text())

    def test_chess_alphabeta_oracle(self) -> None:
        zob = []
        rng = 88776655
        for _ in range(13 * 64):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            hi = rng
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            lo = rng
            zob.append(((hi & 1073741823) << 31) | lo)
        pval = [0, 100, 320, 330, 500, 900, 20000]
        tt_key = [0] * 16384
        tt_val = [0] * 16384
        tt_depth = [-1] * 16384
        tt_flag = [0] * 16384
        tt_move = [0] * 16384
        board = [0] * 64
        nodes = 0
        cur_hash = 0

        def eval_board(stm: int) -> int:
            sc = 0
            for sq, p in enumerate(board):
                if p:
                    r, f = sq >> 3, sq & 7
                    cr = 7 - r if r > 3 else r
                    cf = 7 - f if f > 3 else f
                    center = (cr + cf) * 4
                    if p > 0:
                        sc += pval[p] + center
                        if p == 1:
                            sc += (7 - r) * 5
                    else:
                        ap = -p
                        sc -= pval[ap] + center
                        if ap == 1:
                            sc -= r * 5
            return sc * stm

        dirs = [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)]
        knights = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]

        def gen_moves(stm: int, caps_only: bool, tt_mv: int) -> list[int]:
            mvs = []
            for sq, p in enumerate(board):
                if (stm == 1 and p > 0) or (stm == -1 and p < 0):
                    ap = p * stm
                    r, f = sq >> 3, sq & 7
                    if ap == 1:
                        dr = -1 if stm == 1 else 1
                        nr = r + dr
                        if 0 <= nr < 8:
                            if not caps_only:
                                tsq = nr * 8 + f
                                if board[tsq] == 0:
                                    sc = 800 if nr in (0, 7) else 10
                                    mv = (sq << 6) | tsq
                                    if mv == tt_mv:
                                        sc += 10000
                                    mvs.append((sc << 16) | mv)
                                    if (stm == 1 and r == 6) or (stm == -1 and r == 1):
                                        tsq2 = (r + dr * 2) * 8 + f
                                        if board[tsq2] == 0:
                                            mv2 = (sq << 6) | tsq2
                                            sc2 = 15 + (10000 if mv2 == tt_mv else 0)
                                            mvs.append((sc2 << 16) | mv2)
                            for df in (-1, 1):
                                nf = f + df
                                if 0 <= nf < 8:
                                    tsq = nr * 8 + nf
                                    tp = board[tsq]
                                    if tp * stm < 0:
                                        sc = 1000 + pval[-tp * stm] - 10
                                        mv = (sq << 6) | tsq
                                        if mv == tt_mv:
                                            sc += 10000
                                        mvs.append((sc << 16) | mv)
                    elif ap == 2:
                        for dr, df in knights:
                            nr, nf = r + dr, f + df
                            if 0 <= nr < 8 and 0 <= nf < 8:
                                tsq = nr * 8 + nf
                                tp = board[tsq]
                                if tp == 0 and not caps_only:
                                    mv = (sq << 6) | tsq
                                    sc = 25 + (10000 if mv == tt_mv else 0)
                                    mvs.append((sc << 16) | mv)
                                elif tp * stm < 0:
                                    mv = (sq << 6) | tsq
                                    sc = 1000 + pval[-tp * stm] - 32 + (10000 if mv == tt_mv else 0)
                                    mvs.append((sc << 16) | mv)
                    elif ap == 6:
                        for dr in (-1, 0, 1):
                            for df in (-1, 0, 1):
                                if dr or df:
                                    nr, nf = r + dr, f + df
                                    if 0 <= nr < 8 and 0 <= nf < 8:
                                        tsq = nr * 8 + nf
                                        tp = board[tsq]
                                        if tp == 0 and not caps_only:
                                            mv = (sq << 6) | tsq
                                            sc = 5 + (10000 if mv == tt_mv else 0)
                                            mvs.append((sc << 16) | mv)
                                        elif tp * stm < 0:
                                            mv = (sq << 6) | tsq
                                            sc = 1000 + pval[-tp * stm] - 200 + (10000 if mv == tt_mv else 0)
                                            mvs.append((sc << 16) | mv)
                    else:
                        d_slice = dirs[4:8] if ap == 3 else (dirs[0:4] if ap == 4 else dirs)
                        for dr, df in d_slice:
                            nr, nf = r + dr, f + df
                            while 0 <= nr < 8 and 0 <= nf < 8:
                                tsq = nr * 8 + nf
                                tp = board[tsq]
                                if tp == 0:
                                    if not caps_only:
                                        mv = (sq << 6) | tsq
                                        sc = 20 + (10000 if mv == tt_mv else 0)
                                        mvs.append((sc << 16) | mv)
                                    nr += dr
                                    nf += df
                                else:
                                    if tp * stm < 0:
                                        mv = (sq << 6) | tsq
                                        sc = 1000 + pval[-tp * stm] - ap * 10 + (10000 if mv == tt_mv else 0)
                                        mvs.append((sc << 16) | mv)
                                    break
            return mvs

        def qsearch(ply: int, alpha: int, beta: int, stm: int) -> int:
            nonlocal nodes, cur_hash
            nodes += 1
            stand_pat = eval_board(stm)
            if stand_pat >= beta:
                return beta
            if stand_pat > alpha:
                alpha = stand_pat
            if ply >= 12:
                return alpha
            mvs = gen_moves(stm, True, 0)
            cnt = len(mvs)
            for i in range(cnt):
                best_j = max(range(i, cnt), key=lambda j: mvs[j])
                best_s = mvs[best_j]
                mvs[best_j] = mvs[i]
                mvs[i] = best_s
                mv = best_s & 4095
                from_sq, to_sq = mv >> 6, mv & 63
                mover, cap = board[from_sq], board[to_sq]
                if cap in (6, -6):
                    return 19000 - ply
                old_h = cur_hash
                new_p = 5 * stm if (mover == 1 and (to_sq >> 3) == 0) or (mover == -1 and (to_sq >> 3) == 7) else mover
                board[from_sq] = 0
                board[to_sq] = new_p
                cur_hash = old_h ^ zob[(mover + 6) * 64 + from_sq] ^ zob[(cap + 6) * 64 + to_sq] ^ zob[(new_p + 6) * 64 + to_sq]
                score = -qsearch(ply + 1, -beta, -alpha, -stm)
                board[from_sq] = mover
                board[to_sq] = cap
                cur_hash = old_h
                if score >= beta:
                    return beta
                if score > alpha:
                    alpha = score
            return alpha

        def alphabeta(ply: int, depth: int, alpha: int, beta: int, stm: int) -> int:
            nonlocal nodes, cur_hash
            if depth <= 0:
                return qsearch(ply, alpha, beta, stm)
            nodes += 1
            orig_alpha = alpha
            key = cur_hash ^ (stm + 2)
            idx = key & 16383
            tt_mv = 0
            if tt_flag[idx] != 0 and tt_key[idx] == key:
                tt_mv = tt_move[idx]
                if tt_depth[idx] >= depth:
                    tv, tf = tt_val[idx], tt_flag[idx]
                    if tf == 1:
                        return tv
                    if tf == 2 and tv > alpha:
                        alpha = tv
                    if tf == 3 and tv < beta:
                        beta = tv
                    if alpha >= beta:
                        return tv
            mvs = gen_moves(stm, False, tt_mv)
            cnt = len(mvs)
            if cnt == 0:
                return 0
            best_val, best_mv = -50000, 0
            for i in range(cnt):
                best_j = max(range(i, cnt), key=lambda j: mvs[j])
                best_s = mvs[best_j]
                mvs[best_j] = mvs[i]
                mvs[i] = best_s
                mv = best_s & 4095
                from_sq, to_sq = mv >> 6, mv & 63
                mover, cap = board[from_sq], board[to_sq]
                if cap in (6, -6):
                    return 19000 - ply
                old_h = cur_hash
                new_p = 5 * stm if (mover == 1 and (to_sq >> 3) == 0) or (mover == -1 and (to_sq >> 3) == 7) else mover
                board[from_sq] = 0
                board[to_sq] = new_p
                cur_hash = old_h ^ zob[(mover + 6) * 64 + from_sq] ^ zob[(cap + 6) * 64 + to_sq] ^ zob[(new_p + 6) * 64 + to_sq]
                score = -alphabeta(ply + 1, depth - 1, -beta, -alpha, -stm)
                board[from_sq] = mover
                board[to_sq] = cap
                cur_hash = old_h
                if score > best_val:
                    best_val, best_mv = score, mv
                if score > alpha:
                    alpha = score
                if alpha >= beta:
                    break
            tt_key[idx] = key
            tt_val[idx] = best_val
            tt_depth[idx] = depth
            tt_flag[idx] = 3 if best_val <= orig_alpha else (2 if best_val >= beta else 1)
            tt_move[idx] = best_mv
            return best_val

        ck = 0
        w_pcs = [4, 4, 5, 3, 2]
        for pos in range(6):
            tt_flag[:] = [0] * 16384
            board[:] = [0] * 64
            board[60], board[4] = 6, -6
            prng = 1000003 + pos * 97777
            for p in w_pcs:
                prng = (prng * 1103515245 + 12345) & 0x7FFFFFFF
                wsq = 32 + (prng % 32)
                while board[wsq] != 0:
                    wsq = 32 + ((wsq + 1) % 32)
                board[wsq] = p
                prng = (prng * 1103515245 + 12345) & 0x7FFFFFFF
                bsq = prng % 32
                while board[bsq] != 0:
                    bsq = (bsq + 1) % 32
                board[bsq] = -p
            for _ in range(5):
                prng = (prng * 1103515245 + 12345) & 0x7FFFFFFF
                wsq = 32 + (prng % 24)
                while board[wsq] != 0:
                    wsq = 32 + ((wsq + 1) % 24)
                board[wsq] = 1
                prng = (prng * 1103515245 + 12345) & 0x7FFFFFFF
                bsq = 8 + (prng % 24)
                while board[bsq] != 0:
                    bsq = 8 + ((bsq + 1) % 24)
                board[bsq] = -1
            cur_hash = 0
            for i, p in enumerate(board):
                cur_hash ^= zob[(p + 6) * 64 + i]
            score = alphabeta(0, 4, -40000, 40000, 1)
            best_mv = tt_move[(cur_hash ^ 3) & 16383]
            ck = (ck * 31 + (score + 50000) * 17 + best_mv) % MOD
        self.assertEqual(f"{nodes}\n{ck}\n", (GOLDEN / "chess_alphabeta.txt").read_text())


if __name__ == "__main__":
    unittest.main()
