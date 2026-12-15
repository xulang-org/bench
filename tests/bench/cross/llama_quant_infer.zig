const std = @import("std");

fn polyExp(x: f64) f64 {
    var cx = x;
    if (cx < -20.0) cx = -20.0;
    if (cx > 0.0) cx = 0.0;
    const ln2: f64 = 0.6931471805599453;
    const inv_ln2: f64 = 1.4426950408889634;
    var k: i64 = @intFromFloat(@floor(cx * inv_ln2 + 0.5));
    const r: f64 = cx - @as(f64, @floatFromInt(k)) * ln2;
    var p: f64 = 1.0 / 5040.0;
    p = 1.0 / 720.0 + r * p;
    p = 1.0 / 120.0 + r * p;
    p = 1.0 / 24.0 + r * p;
    p = 1.0 / 6.0 + r * p;
    p = 0.5 + r * p;
    p = 1.0 + r * p;
    p = 1.0 + r * p;
    while (k < 0) {
        p *= 0.5;
        k += 1;
    }
    return p;
}

fn polySin(angle: f64) f64 {
    const two_pi: f64 = 6.283185307179586;
    const pi: f64 = 3.141592653589793;
    const half_pi: f64 = 1.5707963267948966;
    var x: f64 = angle - two_pi * @floor(angle / two_pi);
    if (x > pi) x -= two_pi;
    if (x > half_pi) {
        x = pi - x;
    } else if (x < -half_pi) {
        x = -pi - x;
    }
    const x2 = x * x;
    return x * (1.0 - x2 * (1.0 / 6.0 - x2 * (1.0 / 120.0 - x2 * (1.0 / 5040.0 - x2 * (1.0 / 362880.0 - x2 / 39916800.0)))));
}

fn polyCos(angle: f64) f64 {
    return polySin(angle + 1.5707963267948966);
}

fn rmsnorm(out: []f64, x: []const f64, w: []const f64, w_off: usize, n: usize) void {
    var ss: f64 = 0.0;
    for (0..n) |i| {
        const v = x[i];
        ss += v * v;
    }
    const inv = 1.0 / @sqrt(ss / @as(f64, @floatFromInt(n)) + 1.0e-5);
    for (0..n) |i| {
        out[i] = x[i] * inv * w[w_off + i];
    }
}

fn q8Gemv(
    out: []f64,
    x: []const f64,
    qw: []const i64,
    qs: []const f64,
    w_off: usize,
    s_off: usize,
    rows: usize,
    cols: usize,
) void {
    const gs: usize = 16;
    const g_per_row = cols / gs;
    for (0..rows) |r| {
        var acc: f64 = 0.0;
        const row_w = w_off + r * cols;
        const row_s = s_off + r * g_per_row;
        for (0..g_per_row) |g| {
            const base = row_w + g * gs;
            var dot: f64 = 0.0;
            for (0..gs) |k| {
                dot += @as(f64, @floatFromInt(qw[base + k])) * x[g * gs + k];
            }
            acc += dot * qs[row_s + g];
        }
        out[r] = acc;
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const dim: usize = 64;
    const hidden: usize = 128;
    const n_heads: usize = 4;
    const head_dim: usize = 16;
    const seq_len: usize = 32;
    const layers: usize = 2;
    const vocab: usize = 64;
    const gs: usize = 16;
    var rng: i64 = 20261205;

    const tok_emb = try alloc.alloc(f64, vocab * dim);
    defer alloc.free(tok_emb);
    for (0..vocab * dim) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        tok_emb[i] = @as(f64, @floatFromInt(@rem(rng, 201) - 100)) / 1000.0;
    }

    const rms_w = try alloc.alloc(f64, (layers * 2 + 1) * dim);
    defer alloc.free(rms_w);
    for (0..(layers * 2 + 1) * dim) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        rms_w[i] = 0.8 + @as(f64, @floatFromInt(@rem(rng, 41))) / 100.0;
    }

    const layer_w_elems: usize = 4 * dim * dim + 3 * hidden * dim;
    const total_w: usize = layers * layer_w_elems + vocab * dim;
    const total_s: usize = total_w / gs;

    const qw = try alloc.alloc(i64, total_w);
    defer alloc.free(qw);
    for (0..total_w) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        qw[i] = (rng & 127) - 64;
    }

    const qs = try alloc.alloc(f64, total_s);
    defer alloc.free(qs);
    for (0..total_s) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        qs[i] = (0.5 + @as(f64, @floatFromInt(@rem(rng, 51))) / 100.0) / 512.0;
    }

    const half_hd: usize = head_dim / 2;
    var rope_cos: [32 * 8]f64 = undefined;
    var rope_sin: [32 * 8]f64 = undefined;
    for (0..seq_len) |pos| {
        for (0..half_hd) |j| {
            const denom = @as(i64, 1) << @as(u6, @intCast(j));
            const theta = @as(f64, @floatFromInt(pos)) / @as(f64, @floatFromInt(denom));
            rope_cos[pos * half_hd + j] = polyCos(theta);
            rope_sin[pos * half_hd + j] = polySin(theta);
        }
    }

    var x: [64]f64 = undefined;
    var xb: [64]f64 = undefined;
    var xb2: [64]f64 = undefined;
    var q: [64]f64 = undefined;
    var k: [64]f64 = undefined;
    var v: [64]f64 = undefined;
    var att: [32]f64 = undefined;
    var hb: [128]f64 = undefined;
    var hb2: [128]f64 = undefined;
    var logits: [64]f64 = undefined;

    const k_cache = try alloc.alloc(f64, layers * seq_len * dim);
    defer alloc.free(k_cache);
    @memset(k_cache, 0.0);

    const v_cache = try alloc.alloc(f64, layers * seq_len * dim);
    defer alloc.free(v_cache);
    @memset(v_cache, 0.0);

    var argmax_sum: i64 = 0;
    var logit_sum: f64 = 0.0;
    var token: usize = 7;
    const inv_sqrt_hd: f64 = 1.0 / @sqrt(@as(f64, @floatFromInt(head_dim)));

    for (0..16) |seq_rep| {
        token = (token + seq_rep * 5 + 3) % vocab;
        for (0..seq_len) |pos| {
            for (0..dim) |i| x[i] = tok_emb[token * dim + i];
            for (0..layers) |l| {
                const lw_base = l * layer_w_elems;
                const rm_att_off = l * 2 * dim;
                const rm_ffn_off = rm_att_off + dim;
                rmsnorm(&xb, &x, rms_w, rm_att_off, dim);

                const wq_off = lw_base;
                const wk_off = wq_off + dim * dim;
                const wv_off = wk_off + dim * dim;
                const wo_off = wv_off + dim * dim;
                const w1_off = wo_off + dim * dim;
                const w2_off = w1_off + hidden * dim;
                const w3_off = w2_off + dim * hidden;

                q8Gemv(&q, &xb, qw, qs, wq_off, wq_off / gs, dim, dim);
                q8Gemv(&k, &xb, qw, qs, wk_off, wk_off / gs, dim, dim);
                q8Gemv(&v, &xb, qw, qs, wv_off, wv_off / gs, dim, dim);

                for (0..n_heads) |h| {
                    const base_h = h * head_dim;
                    for (0..half_hd) |j| {
                        const cr = rope_cos[pos * half_hd + j];
                        const sr = rope_sin[pos * half_hd + j];
                        const idx0 = base_h + 2 * j;
                        const idx1 = idx0 + 1;
                        const q0 = q[idx0];
                        const q1 = q[idx1];
                        q[idx0] = q0 * cr - q1 * sr;
                        q[idx1] = q0 * sr + q1 * cr;
                        const k0 = k[idx0];
                        const k1 = k[idx1];
                        k[idx0] = k0 * cr - k1 * sr;
                        k[idx1] = k0 * sr + k1 * cr;
                    }
                }

                const kv_off = (l * seq_len + pos) * dim;
                for (0..dim) |i| {
                    k_cache[kv_off + i] = k[i];
                    v_cache[kv_off + i] = v[i];
                }

                for (0..n_heads) |h| {
                    const base_h = h * head_dim;
                    var max_a: f64 = -1.0e9;
                    for (0..pos + 1) |t| {
                        const tk_off = (l * seq_len + t) * dim + base_h;
                        var dot: f64 = 0.0;
                        for (0..head_dim) |d| dot += q[base_h + d] * k_cache[tk_off + d];
                        const sc = dot * inv_sqrt_hd;
                        att[t] = sc;
                        if (sc > max_a) max_a = sc;
                    }
                    var esum: f64 = 0.0;
                    for (0..pos + 1) |t| {
                        const ev = polyExp(att[t] - max_a);
                        att[t] = ev;
                        esum += ev;
                    }
                    const inv_esum = 1.0 / esum;
                    for (0..head_dim) |d| {
                        var wsum: f64 = 0.0;
                        for (0..pos + 1) |t| {
                            const tv_off = (l * seq_len + t) * dim + base_h;
                            wsum += (att[t] * inv_esum) * v_cache[tv_off + d];
                        }
                        xb[base_h + d] = wsum;
                    }
                }

                q8Gemv(&xb2, &xb, qw, qs, wo_off, wo_off / gs, dim, dim);
                for (0..dim) |i| x[i] += xb2[i];

                rmsnorm(&xb, &x, rms_w, rm_ffn_off, dim);
                q8Gemv(&hb, &xb, qw, qs, w1_off, w1_off / gs, hidden, dim);
                q8Gemv(&hb2, &xb, qw, qs, w3_off, w3_off / gs, hidden, dim);
                for (0..hidden) |i| {
                    const v1 = hb[i];
                    const sig = 0.5 + 0.5 * v1 / (1.0 + @abs(v1));
                    hb[i] = (v1 * sig) * hb2[i];
                }
                q8Gemv(&xb2, &hb, qw, qs, w2_off, w2_off / gs, dim, hidden);
                for (0..dim) |i| x[i] += xb2[i];
            }

            rmsnorm(&xb, &x, rms_w, layers * 2 * dim, dim);
            const cls_off = layers * layer_w_elems;
            q8Gemv(&logits, &xb, qw, qs, cls_off, cls_off / gs, vocab, dim);
            var best_id: usize = 0;
            var best_val: f64 = logits[0];
            for (1..vocab) |i| {
                if (logits[i] > best_val) {
                    best_val = logits[i];
                    best_id = i;
                }
            }
            argmax_sum += @as(i64, @intCast(best_id));
            logit_sum += @abs(best_val);
            token = (best_id + pos + 1) % vocab;
        }
    }

    const logit_rounded: i64 = @intFromFloat(@floor(logit_sum * 1000.0 + 0.5));
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ argmax_sum, logit_rounded });
    try writer.interface.flush();
}
