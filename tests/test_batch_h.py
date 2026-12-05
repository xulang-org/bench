"""Independent goldens and registry contract checks for Batch H (AI infra & media/signal codecs) benchmarks."""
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

BATCH_H_SPECS: dict[str, tuple[tuple[str, ...], str]] = {
    "bpe_tokenizer": (suite.CORE, "ai"),
    "llama_quant_infer": (suite.CORE, "ai"),
    "hnsw_ann_search": (suite.CORE, "ai"),
    "qoi_image_codec": (suite.CORE, "graphics"),
    "jpeg_dct_rle": (suite.CORE, "graphics"),
    "audio_biquad_dsp": (suite.CORE, "graphics"),
    "deflate_codec": (suite.CORE, "systems"),
}


class TestBatchHRegistryAndGoldens(unittest.TestCase):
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

        for name, (langs, cat) in BATCH_H_SPECS.items():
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

    def test_bpe_tokenizer_oracle(self) -> None:
        n_rules = 64
        vocab = 256 + n_rules
        seeds_l = [116, 101, 105, 97, 111, 114, 101, 115, 116, 97, 105, 111, 100, 110, 108, 99, 112, 109, 102, 103, 117, 118, 119, 121, 32, 44, 46, 58, 48, 49, 50, 61]
        seeds_r = [104, 32, 110, 110, 110, 101, 114, 32, 105, 116, 115, 114, 32, 100, 101, 111, 114, 97, 111, 101, 115, 101, 104, 32, 116, 32, 32, 32, 48, 48, 48, 32]
        pair_rank: dict[tuple[int, int], int] = {}
        left_tok = [0] * n_rules
        right_tok = [0] * n_rules
        rng = 13572468
        for i in range(n_rules):
            if i < 32:
                l, r = seeds_l[i], seeds_r[i]
            else:
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                l = 256 + (rng % i)
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                r = (97 + ((rng >> 4) % 26)) if (rng & 1) == 0 else (256 + ((rng >> 4) % i))
            while (l, r) in pair_rank:
                r = (r + 1) % (256 + i)
                if r < 32:
                    r = 32
            left_tok[i] = l
            right_tok[i] = r
            pair_rank[(l, r)] = i

        words = b"the internet and one resting for compiler data : 001020, state. "
        n_bytes = 2048
        corpus = [0] * n_bytes
        for i in range(n_bytes):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            corpus[i] = words[i & 63] if (rng % 5) != 0 else (97 + ((rng >> 8) % 26))

        total_tokens = 0
        ck = 0
        for rep in range(120):
            orig = [
                (97 + ((corpus[(i + rep * 17) & (n_bytes - 1)] + rep) % 26))
                if (i & 31) == 0
                else corpus[(i + rep * 17) & (n_bytes - 1)]
                for i in range(n_bytes)
            ]
            buf = list(orig)
            while len(buf) >= 2:
                best_rank = 999999
                best_pair = (-1, -1)
                for i in range(len(buf) - 1):
                    rk = pair_rank.get((buf[i], buf[i + 1]), -1)
                    if 0 <= rk < best_rank:
                        best_rank = rk
                        best_pair = (buf[i], buf[i + 1])
                if best_rank == 999999:
                    break
                merged = 256 + best_rank
                bl, br = best_pair
                nb: list[int] = []
                i = 0
                blen = len(buf)
                while i < blen:
                    if i + 1 < blen and buf[i] == bl and buf[i + 1] == br:
                        nb.append(merged)
                        i += 2
                    else:
                        nb.append(buf[i])
                        i += 1
                buf = nb
            total_tokens += len(buf)
            dec: list[int] = []
            for t in buf:
                stk = [t]
                while stk:
                    v = stk.pop()
                    if v < 256:
                        dec.append(v)
                    else:
                        ri = v - 256
                        stk.append(right_tok[ri])
                        stk.append(left_tok[ri])
            self.assertEqual(dec, orig)
            h = len(buf)
            for t in buf:
                h = (h * 131 + t) % MOD
            ck = (ck * 31 + h) % MOD

        self.assertEqual(f"{total_tokens}\n{ck}\n", suite.BY_NAME["bpe_tokenizer"].expect)

    def test_llama_quant_infer_oracle(self) -> None:
        def poly_exp(x: float) -> float:
            cx = max(-20.0, min(0.0, x))
            ln2 = 0.6931471805599453
            inv_ln2 = 1.4426950408889634
            k = int(math.floor(cx * inv_ln2 + 0.5))
            r = cx - k * ln2
            p = 1.0 / 5040.0
            for c in (1.0 / 720.0, 1.0 / 120.0, 1.0 / 24.0, 1.0 / 6.0, 0.5, 1.0, 1.0):
                p = c + r * p
            while k < 0:
                p *= 0.5
                k += 1
            return p

        def poly_sin(angle: float) -> float:
            two_pi = 6.283185307179586
            pi = 3.141592653589793
            half_pi = 1.5707963267948966
            x = angle - two_pi * math.floor(angle / two_pi)
            if x > pi:
                x -= two_pi
            if x > half_pi:
                x = pi - x
            elif x < -half_pi:
                x = -pi - x
            x2 = x * x
            return x * (1.0 - x2 * (1.0 / 6.0 - x2 * (1.0 / 120.0 - x2 * (1.0 / 5040.0 - x2 * (1.0 / 362880.0 - x2 / 39916800.0)))))

        def poly_cos(angle: float) -> float:
            return poly_sin(angle + 1.5707963267948966)

        dim, hidden, n_heads, head_dim, seq_len, layers, vocab, gs = 64, 128, 4, 16, 32, 2, 64, 16
        half_hd = head_dim // 2
        rng = 20261205
        tok_emb = []
        for _ in range(vocab * dim):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            tok_emb.append(((rng % 201) - 100) / 1000.0)
        rms_w = []
        for _ in range((layers * 2 + 1) * dim):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            rms_w.append(0.8 + (rng % 41) / 100.0)
        layer_w_elems = 4 * dim * dim + 3 * hidden * dim
        total_w = layers * layer_w_elems + vocab * dim
        qw = []
        for _ in range(total_w):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            qw.append((rng & 127) - 64)
        qs = []
        for _ in range(total_w // gs):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            qs.append((0.5 + (rng % 51) / 100.0) / 512.0)

        rope_cos = []
        rope_sin = []
        for pos in range(seq_len):
            for j in range(half_hd):
                theta = pos / float(1 << j)
                rope_cos.append(poly_cos(theta))
                rope_sin.append(poly_sin(theta))

        def rmsnorm(x: list[float], w_off: int) -> list[float]:
            ss = sum(v * v for v in x)
            inv = 1.0 / math.sqrt(ss / dim + 1.0e-5)
            return [x[i] * inv * rms_w[w_off + i] for i in range(dim)]

        def q8_gemv(x: list[float], w_off: int, rows: int, cols: int) -> list[float]:
            s_off = w_off // gs
            g_per_row = cols // gs
            out = [0.0] * rows
            for r in range(rows):
                acc = 0.0
                row_w = w_off + r * cols
                row_s = s_off + r * g_per_row
                for g in range(g_per_row):
                    base = row_w + g * gs
                    dot = 0.0
                    for k in range(gs):
                        dot += qw[base + k] * x[g * gs + k]
                    acc += dot * qs[row_s + g]
                out[r] = acc
            return out

        k_cache = [0.0] * (layers * seq_len * dim)
        v_cache = [0.0] * (layers * seq_len * dim)
        argmax_sum = 0
        logit_sum = 0.0
        token = 7
        inv_sqrt_hd = 1.0 / math.sqrt(head_dim)

        for seq_rep in range(16):
            token = (token + seq_rep * 5 + 3) % vocab
            for pos in range(seq_len):
                x = tok_emb[token * dim : (token + 1) * dim]
                for l in range(layers):
                    lw = l * layer_w_elems
                    xb = rmsnorm(x, l * 2 * dim)
                    wq_off = lw
                    wk_off = wq_off + dim * dim
                    wv_off = wk_off + dim * dim
                    wo_off = wv_off + dim * dim
                    w1_off = wo_off + dim * dim
                    w2_off = w1_off + hidden * dim
                    w3_off = w2_off + dim * hidden
                    q = q8_gemv(xb, wq_off, dim, dim)
                    k = q8_gemv(xb, wk_off, dim, dim)
                    v = q8_gemv(xb, wv_off, dim, dim)
                    for h in range(n_heads):
                        bh = h * head_dim
                        for j in range(half_hd):
                            cr = rope_cos[pos * half_hd + j]
                            sr = rope_sin[pos * half_hd + j]
                            i0, i1 = bh + 2 * j, bh + 2 * j + 1
                            q[i0], q[i1] = q[i0] * cr - q[i1] * sr, q[i0] * sr + q[i1] * cr
                            k[i0], k[i1] = k[i0] * cr - k[i1] * sr, k[i0] * sr + k[i1] * cr
                    kv_off = (l * seq_len + pos) * dim
                    k_cache[kv_off : kv_off + dim] = k
                    v_cache[kv_off : kv_off + dim] = v
                    xb_att = [0.0] * dim
                    for h in range(n_heads):
                        bh = h * head_dim
                        att = []
                        for t in range(pos + 1):
                            tk = (l * seq_len + t) * dim + bh
                            dot = sum(q[bh + d] * k_cache[tk + d] for d in range(head_dim))
                            att.append(dot * inv_sqrt_hd)
                        ma = max(att)
                        exps = [poly_exp(a - ma) for a in att]
                        inv_es = 1.0 / sum(exps)
                        for d in range(head_dim):
                            xb_att[bh + d] = sum((exps[t] * inv_es) * v_cache[(l * seq_len + t) * dim + bh + d] for t in range(pos + 1))
                    xb2 = q8_gemv(xb_att, wo_off, dim, dim)
                    x = [x[i] + xb2[i] for i in range(dim)]
                    xb = rmsnorm(x, l * 2 * dim + dim)
                    hb = q8_gemv(xb, w1_off, hidden, dim)
                    hb2 = q8_gemv(xb, w3_off, hidden, dim)
                    hb = [(v1 * (0.5 + 0.5 * v1 / (1.0 + abs(v1)))) * v3 for v1, v3 in zip(hb, hb2)]
                    xb2 = q8_gemv(hb, w2_off, dim, hidden)
                    x = [x[i] + xb2[i] for i in range(dim)]
                xb = rmsnorm(x, layers * 2 * dim)
                logits = q8_gemv(xb, layers * layer_w_elems, vocab, dim)
                best_id = 0
                best_val = logits[0]
                for i in range(1, vocab):
                    if logits[i] > best_val:
                        best_val = logits[i]
                        best_id = i
                argmax_sum += best_id
                logit_sum += abs(best_val)
                token = (best_id + pos + 1) % vocab

        scaled = logit_sum * 1000.0
        self.assertGreater(abs((scaled - math.floor(scaled)) - 0.5), 0.05)
        self.assertEqual(f"{argmax_sum}\n{int(math.floor(scaled + 0.5))}\n", suite.BY_NAME["llama_quant_infer"].expect)

    def test_hnsw_ann_search_oracle(self) -> None:
        import heapq

        n_nodes, dim, m_max, m0, ef_const, ef_search, n_queries = 2048, 16, 8, 16, 16, 24, 1600
        rng = 31415926
        vecs = []
        for _ in range(n_nodes):
            v = []
            for _ in range(dim):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                v.append((rng & 255) - 128)
            vecs.append(v)

        node_lvl = []
        for _ in range(n_nodes):
            rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
            r = (rng >> 8) & 63
            node_lvl.append(3 if r == 0 else 2 if r <= 3 else 1 if r <= 15 else 0)

        adj: list[list[list[int]]] = [[[] for _ in range(n_nodes)] for _ in range(4)]

        def l2_sq(v1: list[int], v2: list[int]) -> int:
            return sum((a - b) * (a - b) for a, b in zip(v1, v2))

        total_hops = 0

        def search_layer(qvec: list[int], entry: int, lvl: int, ef: int) -> list[tuple[int, int]]:
            nonlocal total_hops
            vis = {entry}
            d0 = l2_sq(vecs[entry], qvec)
            cand = [(d0, entry)]
            res = [(d0, entry)]
            while cand:
                cd, cid = heapq.heappop(cand)
                wd, wid = res[-1]
                if len(res) >= ef and (cd, cid) > (wd, wid):
                    break
                for nb in adj[lvl][cid]:
                    if nb not in vis:
                        vis.add(nb)
                        total_hops += 1
                        nd = l2_sq(vecs[nb], qvec)
                        if len(res) < ef or (nd, nb) < res[-1]:
                            heapq.heappush(cand, (nd, nb))
                            res.append((nd, nb))
                            res.sort()
                            if len(res) > ef:
                                res.pop()
            return res

        entry = 0
        max_lvl = node_lvl[0]
        for u in range(1, n_nodes):
            ulvl = node_lvl[u]
            cur = entry
            cur_d = l2_sq(vecs[cur], vecs[u])
            for lv in range(max_lvl, ulvl, -1):
                changed = True
                while changed:
                    changed = False
                    for nb in adj[lv][cur]:
                        total_hops += 1
                        nd = l2_sq(vecs[nb], vecs[u])
                        if (nd, nb) < (cur_d, cur):
                            cur_d, cur, changed = nd, nb, True
            for lv in range(min(max_lvl, ulvl), -1, -1):
                res = search_layer(vecs[u], cur, lv, ef_const)
                m_lim = m0 if lv == 0 else m_max
                for _d, nb in res[:m_lim]:
                    adj[lv][u].append(nb)
                    if len(adj[lv][nb]) < m_lim:
                        adj[lv][nb].append(u)
                    else:
                        du = l2_sq(vecs[nb], vecs[u])
                        worst_idx = -1
                        worst_val = du
                        for j, existing in enumerate(adj[lv][nb]):
                            dj = l2_sq(vecs[nb], vecs[existing])
                            if dj > worst_val:
                                worst_val = dj
                                worst_idx = j
                        if worst_idx >= 0:
                            adj[lv][nb][worst_idx] = u
                if res:
                    cur = res[0][1]
            if ulvl > max_lvl:
                max_lvl = ulvl
                entry = u

        ck = 0
        for _ in range(n_queries):
            qv = []
            for _ in range(dim):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                qv.append((rng & 255) - 128)
            cur = entry
            cur_d = l2_sq(vecs[cur], qv)
            for lv in range(max_lvl, 0, -1):
                changed = True
                while changed:
                    changed = False
                    for nb in adj[lv][cur]:
                        total_hops += 1
                        nd = l2_sq(vecs[nb], qv)
                        if (nd, nb) < (cur_d, cur):
                            cur_d, cur, changed = nd, nb, True
            res = search_layer(qv, cur, 0, ef_search)
            h = 0
            for d, rid in res[:8]:
                h = (h * 131 + rid * 17 + (d & 65535)) % MOD
            ck = (ck * 31 + h) % MOD

        self.assertEqual(f"{total_hops}\n{ck}\n", suite.BY_NAME["hnsw_ann_search"].expect)

    def test_qoi_image_codec_oracle(self) -> None:
        w = h = 256
        npix = w * h
        src = bytearray(npix * 4)
        rng = 77889901
        for y in range(h):
            for x in range(w):
                idx = (y * w + x) * 4
                if 40 <= y < 100 and 32 <= x < 160:
                    band = (x >> 4) & 3
                    src[idx : idx + 4] = bytes((40 + band * 20, 120 + band * 15, 200 - band * 10, 255))
                elif 110 <= y < 200:
                    src[idx : idx + 4] = bytes(((x + y) & 255, (x * 2 + y) & 255, (y * 2 + (x >> 1)) & 255, 255))
                else:
                    rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                    a = (128 + ((rng >> 4) & 127)) if (rng & 7) == 0 else 255
                    src[idx : idx + 4] = bytes(((x ^ (rng >> 8)) & 255, (y ^ (rng >> 12)) & 255, ((x + y) ^ (rng >> 16)) & 255, a))

        total_encoded = 0
        ck = 0
        for p_idx in range(16):
            for i in range(len(src)):
                src[i] = (src[i] + ((i + p_idx) & 1)) & 255
            enc = bytearray(b"qoif\x00\x00\x01\x00\x00\x00\x01\x00\x04\x00")
            idx_tbl = [(0, 0, 0, 0)] * 64
            pr, pg, pb, pa = 0, 0, 0, 255
            run = 0
            for p in range(npix):
                r, g, b, a = src[p * 4 : p * 4 + 4]
                if (r, g, b, a) == (pr, pg, pb, pa):
                    run += 1
                    if run == 62 or p == npix - 1:
                        enc.append(192 | (run - 1))
                        run = 0
                else:
                    if run > 0:
                        enc.append(192 | (run - 1))
                        run = 0
                    hp = (r * 3 + g * 5 + b * 7 + a * 11) & 63
                    if idx_tbl[hp] == (r, g, b, a):
                        enc.append(hp)
                    else:
                        idx_tbl[hp] = (r, g, b, a)
                        if a == pa:
                            vr = ((r - pr + 128) & 255) - 128
                            vg = ((g - pg + 128) & 255) - 128
                            vb = ((b - pb + 128) & 255) - 128
                            vg_r, vg_b = vr - vg, vb - vg
                            if -2 <= vr <= 1 and -2 <= vg <= 1 and -2 <= vb <= 1:
                                enc.append(64 | ((vr + 2) << 4) | ((vg + 2) << 2) | (vb + 2))
                            elif -8 <= vg_r <= 7 and -32 <= vg <= 31 and -8 <= vg_b <= 7:
                                enc.append(128 | (vg + 32))
                                enc.append(((vg_r + 8) << 4) | (vg_b + 8))
                            else:
                                enc.extend((254, r, g, b))
                        else:
                            enc.extend((255, r, g, b, a))
                pr, pg, pb, pa = r, g, b, a
            enc.extend(b"\x00\x00\x00\x00\x00\x00\x00\x01")
            total_encoded += len(enc)

            # Decode and verify
            idx_tbl = [(0, 0, 0, 0)] * 64
            dp = 14
            end_lim = len(enc) - 8
            r, g, b, a, run = 0, 0, 0, 255, 0
            dec = bytearray(npix * 4)
            for p in range(npix):
                if run > 0:
                    run -= 1
                elif dp < end_lim:
                    b1 = enc[dp]
                    dp += 1
                    if b1 == 254:
                        r, g, b = enc[dp], enc[dp + 1], enc[dp + 2]
                        dp += 3
                    elif b1 == 255:
                        r, g, b, a = enc[dp], enc[dp + 1], enc[dp + 2], enc[dp + 3]
                        dp += 4
                    else:
                        tag = b1 & 192
                        if tag == 0:
                            r, g, b, a = idx_tbl[b1]
                        elif tag == 64:
                            r = (r + ((b1 >> 4) & 3) - 2) & 255
                            g = (g + ((b1 >> 2) & 3) - 2) & 255
                            b = (b + (b1 & 3) - 2) & 255
                        elif tag == 128:
                            b2 = enc[dp]
                            dp += 1
                            vg = (b1 & 63) - 32
                            r = (r + vg - 8 + ((b2 >> 4) & 15)) & 255
                            g = (g + vg) & 255
                            b = (b + vg - 8 + (b2 & 15)) & 255
                        else:
                            run = b1 & 63
                    idx_tbl[(r * 3 + g * 5 + b * 7 + a * 11) & 63] = (r, g, b, a)
                dec[p * 4 : p * 4 + 4] = bytes((r, g, b, a))
            self.assertEqual(dec, src)
            h_sum = len(enc)
            for v in dec[::16]:
                h_sum = (h_sum * 131 + v) % MOD
            ck = (ck * 31 + h_sum) % MOD

        self.assertEqual(f"{total_encoded}\n{ck}\n", suite.BY_NAME["qoi_image_codec"].expect)

    def test_jpeg_dct_rle_oracle(self) -> None:
        qmat = [
            16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55,
            14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
            18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
            49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99,
        ]
        zigzag = [
            0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
            12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
            35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
            58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
        ]
        dct_c = [
            362, 362, 362, 362, 362, 362, 362, 362,
            502, 426, 284, 100, -100, -284, -426, -502,
            473, 196, -196, -473, -473, -196, 196, 473,
            426, -100, -502, -284, 284, 502, 100, -426,
            362, -362, -362, 362, 362, -362, -362, 362,
            284, -502, 100, 426, -426, -100, 502, -284,
            196, -473, 473, -196, -196, 473, -473, 196,
            100, -284, 426, -502, 502, -426, 284, -100,
        ]

        def tdiv(num: int, den: int) -> int:
            return int(num / den)

        w = h = 256
        img = [0] * (w * h)
        rng = 66778899
        for y in range(h):
            for x in range(w):
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                img[y * w + x] = (((x * 3 + y * 5) >> 2) + (rng & 31)) & 255

        total_rle = 0
        ck = 0
        for p_idx in range(16):
            prev_dc = 0
            for by in range(32):
                for bx in range(32):
                    base_y, base_x = by * 8, bx * 8
                    tmp = [0] * 64
                    for u in range(8):
                        for col in range(8):
                            s = sum(dct_c[u * 8 + r] * (img[(base_y + r) * w + base_x + col] - 128 + p_idx) for r in range(8))
                            tmp[u * 8 + col] = tdiv(s, 1024)
                    coef = [0] * 64
                    for u in range(8):
                        for v in range(8):
                            s = sum(tmp[u * 8 + col] * dct_c[v * 8 + col] for col in range(8))
                            val = tdiv(s, 1024)
                            q = qmat[u * 8 + v]
                            coef[u * 8 + v] = (val + q // 2) // q if val >= 0 else -((-val + q // 2) // q)
                    zz = [coef[zigzag[i]] for i in range(64)]
                    bh = (zz[0] - prev_dc) & 65535
                    prev_dc = zz[0]
                    total_rle += 1
                    last_nz = 63
                    while last_nz > 0 and zz[last_nz] == 0:
                        last_nz -= 1
                    zeros = 0
                    for i in range(1, last_nz + 1):
                        if zz[i] == 0:
                            zeros += 1
                            if zeros == 16:
                                total_rle += 1
                                bh = (bh * 33 + 240) % MOD
                                zeros = 0
                        else:
                            total_rle += 1
                            bh = (bh * 33 + (zeros << 8) + (zz[i] & 255)) % MOD
                            zeros = 0
                    if last_nz < 63:
                        total_rle += 1
                    deq = [coef[i] * qmat[i] for i in range(64)]
                    for r in range(8):
                        for v in range(8):
                            tmp[r * 8 + v] = tdiv(sum(dct_c[u * 8 + r] * deq[u * 8 + v] for u in range(8)), 1024)
                    recon0 = max(0, min(255, tdiv(sum(tmp[0 * 8 + v] * dct_c[v * 8 + 0] for v in range(8)), 1024) + 128))
                    recon63 = max(0, min(255, tdiv(sum(tmp[7 * 8 + v] * dct_c[v * 8 + 7] for v in range(8)), 1024) + 128))
                    ck = (ck * 31 + bh + recon0 + recon63) % MOD

        self.assertEqual(f"{total_rle}\n{ck}\n", suite.BY_NAME["jpeg_dct_rle"].expect)

    def test_audio_biquad_dsp_oracle(self) -> None:
        b0 = [0.0674552738890719, 0.2928932188134525, 0.1453240415591731, 0.4208077785354328]
        b1 = [0.1349105477781438, 0.0, -0.2906480831183462, 0.8416155570708656]
        b2 = [0.0674552738890719, -0.2928932188134525, 0.1453240415591731, 0.4208077785354328]
        a1 = [-1.1429805025399011, -0.585786437626905, -0.7834512345678901, 0.3695273773512415]
        a2 = [0.4128015980961886, 0.1715728752538099, 0.3210987654321099, 0.1958157126558319]
        fir = [0.012, 0.025, 0.044, 0.068, 0.092, 0.114, 0.130, 0.140, 0.140, 0.130, 0.114, 0.092, 0.068, 0.044, 0.025, 0.012]
        z1 = [0.0] * 8
        z2 = [0.0] * 8
        hist_l = [0.0] * 16
        hist_r = [0.0] * 16
        hpos = 0
        rng = 987654321
        peak_crossings = 0
        rms_sum = 0.0
        for fr in range(384):
            sq_sum = 0.0
            prev_l = 0.0
            for s in range(1024):
                t1 = ((s * 7 + fr * 13) & 63) - 32
                t2 = ((s * 19 + fr * 5) & 127) - 64
                rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                noise = ((rng & 255) - 128) / 2048.0
                xl = t1 / 32.0 + t2 / 128.0 + noise
                xr = t2 / 64.0 - t1 / 48.0 - noise
                for st in range(4):
                    yl = b0[st] * xl + z1[st]
                    z1[st] = b1[st] * xl - a1[st] * yl + z2[st]
                    z2[st] = b2[st] * xl - a2[st] * yl
                    xl = yl
                    ri = 4 + st
                    yr = b0[st] * xr + z1[ri]
                    z1[ri] = b1[st] * xr - a1[st] * yr + z2[ri]
                    z2[ri] = b2[st] * xr - a2[st] * yr
                    xr = yr
                hist_l[hpos] = xl
                hist_r[hpos] = xr
                if (s & 1) == 1:
                    fl = sum(fir[k] * hist_l[(hpos - k) & 15] for k in range(16))
                    fr_s = sum(fir[k] * hist_r[(hpos - k) & 15] for k in range(16))
                    if (prev_l <= 0.0005 and fl > 0.0005) or (prev_l >= -0.0005 and fl < -0.0005):
                        peak_crossings += 1
                    prev_l = fl
                    sq_sum += fl * fl + fr_s * fr_s
                hpos = (hpos + 1) & 15
            rms_sum += math.sqrt(sq_sum / 1024.0)

        scaled = rms_sum * 10000.0
        self.assertGreater(abs((scaled - math.floor(scaled)) - 0.5), 0.05)
        self.assertEqual(f"{peak_crossings}\n{int(math.floor(scaled + 0.5))}\n", suite.BY_NAME["audio_biquad_dsp"].expect)

    def test_deflate_codec_oracle(self) -> None:
        def rev_bits(val: int, nbits: int) -> int:
            r = 0
            for _ in range(nbits):
                r = (r << 1) | (val & 1)
                val >>= 1
            return r

        sym_code = [0] * 288
        sym_len = [0] * 288
        for s in range(288):
            if s <= 143:
                sym_code[s], sym_len[s] = rev_bits(48 + s, 8), 8
            elif s <= 255:
                sym_code[s], sym_len[s] = rev_bits(400 + (s - 144), 9), 9
            elif s <= 279:
                sym_code[s], sym_len[s] = rev_bits(s - 256, 7), 7
            else:
                sym_code[s], sym_len[s] = rev_bits(192 + (s - 280), 8), 8

        len_base = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
        len_extra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
        dist_base = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
        dist_extra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

        dec_lut = [-1] * 512
        for s in range(288):
            nb, rc = sym_len[s], sym_code[s]
            for v in range(rc, 512, 1 << nb):
                dec_lut[v] = (s << 4) | nb

        blk_size = 16384
        rng = 11223344
        total_bits = 0
        ck = 0
        for p_idx in range(4):
            for bi in range(16):
                src = [0] * blk_size
                for i in range(blk_size):
                    if (i & 63) < 40:
                        v = 97 + ((i + bi * 3 + p_idx) % 24)
                        if (i & 7) == 0:
                            v = 32
                        if (i & 15) == 15:
                            v = 58
                        src[i] = v
                    else:
                        rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
                        src[i] = (rng >> 8) & 127

                head = [-1] * 4096
                prev = [-1] * blk_size
                enc: list[int] = []
                bb = 0
                bc = 0

                def put_bits(code: int, nbits: int) -> None:
                    nonlocal bb, bc
                    bb |= code << bc
                    bc += nbits
                    while bc >= 8:
                        enc.append(bb & 255)
                        bb >>= 8
                        bc -= 8

                pos = 0
                while pos < blk_size:
                    best_len = 0
                    best_dist = 0
                    if pos + 3 <= blk_size:
                        h = ((src[pos] * 31 + src[pos + 1]) * 31 + src[pos + 2]) & 4095
                        cand = head[h]
                        prev[pos] = cand
                        head[h] = pos
                        steps = 0
                        while cand >= 0 and steps < 16:
                            dist = pos - cand
                            if 0 < dist <= 32768:
                                max_l = min(258, blk_size - pos)
                                ml = 0
                                while ml < max_l and src[cand + ml] == src[pos + ml]:
                                    ml += 1
                                if ml >= 3 and ml > best_len:
                                    best_len, best_dist = ml, dist
                                    if best_len == 258:
                                        break
                            cand = prev[cand]
                            steps += 1
                    if best_len >= 3:
                        li = 0
                        while li < 28 and len_base[li + 1] <= best_len:
                            li += 1
                        put_bits(sym_code[257 + li], sym_len[257 + li])
                        if len_extra[li] > 0:
                            put_bits(best_len - len_base[li], len_extra[li])
                        di = 0
                        while di < 29 and dist_base[di + 1] <= best_dist:
                            di += 1
                        put_bits(rev_bits(di, 5), 5)
                        if dist_extra[di] > 0:
                            put_bits(best_dist - dist_base[di], dist_extra[di])
                        end_pos = pos + best_len
                        for p2 in range(pos + 1, min(end_pos, blk_size - 2)):
                            h2 = ((src[p2] * 31 + src[p2 + 1]) * 31 + src[p2 + 2]) & 4095
                            prev[p2] = head[h2]
                            head[h2] = p2
                        pos = end_pos
                    else:
                        put_bits(sym_code[src[pos]], sym_len[src[pos]])
                        pos += 1

                put_bits(sym_code[256], sym_len[256])
                total_bits += len(enc) * 8 + bc
                if bc > 0:
                    enc.append(bb & 255)

                # Decode and verify
                bpos = 0
                bb = 0
                bc = 0
                dec: list[int] = []

                def get_bits(nbits: int) -> int:
                    nonlocal bpos, bb, bc
                    while bc < nbits:
                        b = enc[bpos] if bpos < len(enc) else 0
                        if bpos < len(enc):
                            bpos += 1
                        bb |= b << bc
                        bc += 8
                    res = bb & ((1 << nbits) - 1)
                    bb >>= nbits
                    bc -= nbits
                    return res

                while True:
                    while bc < 9 and bpos < len(enc):
                        bb |= enc[bpos] << bc
                        bpos += 1
                        bc += 8
                    entry = dec_lut[bb & 511]
                    sym = entry >> 4
                    nb = entry & 15
                    bb >>= nb
                    bc -= nb
                    if sym < 256:
                        dec.append(sym)
                    elif sym == 256:
                        break
                    else:
                        li = sym - 257
                        mlen = len_base[li] + (get_bits(len_extra[li]) if len_extra[li] > 0 else 0)
                        di = rev_bits(get_bits(5), 5)
                        mdist = dist_base[di] + (get_bits(dist_extra[di]) if dist_extra[di] > 0 else 0)
                        for _ in range(mlen):
                            dec.append(dec[-mdist])
                self.assertEqual(dec, src)
                h_blk = len(enc)
                for v in dec[::8]:
                    h_blk = (h_blk * 131 + v) % MOD
                ck = (ck * 31 + h_blk) % MOD

        self.assertEqual(f"{total_bits}\n{ck}\n", suite.BY_NAME["deflate_codec"].expect)


if __name__ == "__main__":
    unittest.main()
