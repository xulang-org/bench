const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

fn ilog2X1000(x: i64, lut: *const [16]i64) i64 {
    var b: i64 = 0;
    var t: i64 = x;
    while (t >= 2) {
        t >>= 1;
        b += 1;
    }
    const shift: u6 = @intCast(b);
    const frac: usize = @intCast(((x - (@as(i64, 1) << shift)) << 4) >> shift);
    return b * 1000 + lut[frac];
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const n_docs: usize = 6000;
    const vocab: usize = 2048;
    var rng: i64 = 777654321;
    const lut: [16]i64 = .{ 0, 87, 170, 248, 322, 392, 459, 524, 585, 644, 700, 755, 807, 858, 907, 954 };

    const doc_len = try alloc.alloc(i64, n_docs);
    defer alloc.free(doc_len);
    @memset(doc_len, 0);
    const scores = try alloc.alloc(i64, n_docs);
    defer alloc.free(scores);
    @memset(scores, 0);
    const stamp = try alloc.alloc(i64, n_docs);
    defer alloc.free(stamp);
    @memset(stamp, 0);
    const touched = try alloc.alloc(i32, n_docs);
    defer alloc.free(touched);

    const df = try alloc.alloc(i64, vocab);
    defer alloc.free(df);
    @memset(df, 0);
    const post_off = try alloc.alloc(i32, vocab + 1);
    defer alloc.free(post_off);
    @memset(post_off, 0);
    const cur = try alloc.alloc(i32, vocab);
    defer alloc.free(cur);
    const idf = try alloc.alloc(i64, vocab);
    defer alloc.free(idf);
    @memset(idf, 0);

    const raw_cap = n_docs * 56;
    const raw_d = try alloc.alloc(i32, raw_cap);
    defer alloc.free(raw_d);
    const raw_t = try alloc.alloc(i32, raw_cap);
    defer alloc.free(raw_t);
    const raw_f = try alloc.alloc(i64, raw_cap);
    defer alloc.free(raw_f);
    var raw_len: usize = 0;
    var tmp: [64]i32 = undefined;

    var total_len: i64 = 0;
    for (0..n_docs) |d| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const dl: usize = @intCast(24 + @rem(rng, 32));
        doc_len[d] = @intCast(dl);
        total_len += @as(i64, @intCast(dl));
        for (0..dl) |j| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            var term: i32 = 0;
            if (@rem(rng, 3) == 0) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                term = @intCast(@rem(rng, 64));
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                term = 64 + @as(i32, @intCast(@rem(rng, @as(i64, @intCast(vocab - 64)))));
            }
            tmp[j] = term;
        }
        for (1..dl) |j| {
            const key = tmp[j];
            var p: isize = @as(isize, @intCast(j)) - 1;
            while (p >= 0 and tmp[@intCast(p)] > key) {
                tmp[@intCast(p + 1)] = tmp[@intCast(p)];
                p -= 1;
            }
            tmp[@intCast(p + 1)] = key;
        }
        var j: usize = 0;
        while (j < dl) {
            const term = tmp[j];
            var cnt: usize = 1;
            while (j + cnt < dl and tmp[j + cnt] == term) {
                cnt += 1;
            }
            const uterm: usize = @intCast(term);
            df[uterm] += 1;
            raw_d[raw_len] = @intCast(d);
            raw_t[raw_len] = term;
            raw_f[raw_len] = @intCast(cnt);
            raw_len += 1;
            j += cnt;
        }
    }

    for (0..vocab) |t| {
        post_off[t + 1] = post_off[t] + @as(i32, @intCast(df[t]));
        cur[t] = post_off[t];
    }
    const total_p: usize = @intCast(post_off[vocab]);
    const post_doc = try alloc.alloc(i32, total_p);
    defer alloc.free(post_doc);
    const post_tf = try alloc.alloc(i64, total_p);
    defer alloc.free(post_tf);
    for (0..raw_len) |i| {
        const term: usize = @intCast(raw_t[i]);
        const idx = cur[term];
        const uidx: usize = @intCast(idx);
        post_doc[uidx] = raw_d[i];
        post_tf[uidx] = raw_f[i];
        cur[term] = idx + 1;
    }

    for (0..vocab) |t| {
        if (df[t] > 0) {
            const ratio_x1024 = @divTrunc(((@as(i64, @intCast(n_docs)) - df[t]) * 2 + 1) * 1024, df[t] * 2 + 1) + 1024;
            idf[t] = ilog2X1000(ratio_x1024, &lut) - 10000;
        }
    }

    const avgdl_x100 = @divTrunc(total_len * 100, @as(i64, @intCast(n_docs)));
    const dl_norm = try alloc.alloc(i64, n_docs);
    defer alloc.free(dl_norm);
    for (0..n_docs) |d| {
        dl_norm[d] = 250 + @divTrunc(750 * doc_len[d] * 100, avgdl_x100);
    }

    var qterms: [5]i32 = undefined;
    var top_d: [10]i32 = undefined;
    var top_s: [10]i64 = undefined;
    var total_hits: i64 = 0;
    var ck: i64 = 0;

    var q: i64 = 1;
    while (q <= 2000) : (q += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const qn: usize = @intCast(3 + @rem(rng, 3));
        rng = (rng * 1103515245 + 12345) & 2147483647;
        qterms[0] = @intCast(@rem(rng, 64));
        for (1..qn) |j| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            qterms[j] = 64 + @as(i32, @intCast(@rem(rng, @as(i64, @intCast(vocab - 64)))));
        }
        var t_cnt: usize = 0;
        for (0..qn) |j| {
            const term: usize = @intCast(qterms[j]);
            const it = idf[term];
            if (it > 0) {
                const pstart: usize = @intCast(post_off[term]);
                const pend: usize = @intCast(post_off[term + 1]);
                for (pstart..pend) |p| {
                    const doc_i = post_doc[p];
                    const udoc: usize = @intCast(doc_i);
                    const tf = post_tf[p];
                    const sc = @divTrunc(it * tf * 2200, tf * 1000 + @divTrunc(12 * dl_norm[udoc], 10));
                    if (stamp[udoc] != q) {
                        stamp[udoc] = q;
                        scores[udoc] = sc;
                        touched[t_cnt] = doc_i;
                        t_cnt += 1;
                    } else {
                        scores[udoc] += sc;
                    }
                }
            }
        }
        var k_found: usize = 0;
        for (0..t_cnt) |i| {
            const doc_i = touched[i];
            const s = scores[@intCast(doc_i)];
            if (k_found < 10 or s > top_s[9] or (s == top_s[9] and doc_i < top_d[9])) {
                var pos: usize = 9;
                if (k_found < 10) {
                    pos = k_found;
                    k_found += 1;
                }
                while (pos > 0 and (s > top_s[pos - 1] or (s == top_s[pos - 1] and doc_i < top_d[pos - 1]))) {
                    top_s[pos] = top_s[pos - 1];
                    top_d[pos] = top_d[pos - 1];
                    pos -= 1;
                }
                top_s[pos] = s;
                top_d[pos] = doc_i;
            }
        }
        total_hits += @intCast(k_found);
        for (0..k_found) |r| {
            ck = @rem(ck * 31 + @as(i64, top_d[r]) * 10007 + top_s[r], MOD_V);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_hits, ck });
    try writer.interface.flush();
}
