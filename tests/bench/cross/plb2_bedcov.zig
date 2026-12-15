const std = @import("std");

inline fn lcg(seed: i64) i64 {
    return (seed * 1103515245 + 12345) & 2147483647;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const n: usize = 200000;
    const q: usize = 200000;

    const st = try alloc.alloc(i64, n);
    defer alloc.free(st);
    const en = try alloc.alloc(i64, n);
    defer alloc.free(en);
    const max_en = try alloc.alloc(i64, n);
    defer alloc.free(max_en);
    @memset(max_en, 0);
    const qst = try alloc.alloc(i64, q);
    defer alloc.free(qst);
    const qen = try alloc.alloc(i64, q);
    defer alloc.free(qen);

    var seed: i64 = 123456789;
    var cur_st: i64 = 0;
    for (0..n) |i| {
        seed = lcg(seed);
        cur_st += @rem(seed, 100);
        seed = lcg(seed);
        const ln = 1 + @rem(seed, 5000);
        st[i] = cur_st;
        en[i] = cur_st + ln;
    }
    const max_coord = cur_st + 1;

    for (0..q) |i| {
        seed = lcg(seed);
        const qs = @rem(seed, max_coord);
        seed = lcg(seed);
        const ln = 1 + @rem(seed, 5000);
        qst[i] = qs;
        qen[i] = qs + ln;
    }

    var idx: usize = 0;
    while (idx < n) : (idx += 2) {
        max_en[idx] = en[idx];
    }

    var k: u6 = 1;
    while ((@as(usize, 1) << k) <= n) {
        const x: usize = @as(usize, 1) << (k - 1);
        const start_idx: usize = (x << 1) - 1;
        const step: usize = x << 2;
        var i = start_idx;
        while (i < n) : (i += step) {
            const el = max_en[i - x];
            var er: i64 = undefined;
            if (i + x < n) {
                er = max_en[i + x];
            } else {
                er = en[i];
                var lim = i + (x << 1);
                if (lim > n) lim = n;
                for (i + 1..lim) |j| {
                    if (en[j] > er) er = en[j];
                }
            }
            var e = en[i];
            if (el > e) e = el;
            if (er > e) e = er;
            max_en[i] = e;
        }
        k += 1;
    }
    const max_k: u6 = k - 1;

    var sk: [64]u6 = undefined;
    var sx: [64]usize = undefined;
    var sw: [64]u8 = undefined;
    var hits: i64 = 0;
    var cov_sum: i64 = 0;
    const root_x: usize = (@as(usize, 1) << max_k) - 1;

    for (0..q) |qi| {
        const qs = qst[qi];
        const qe = qen[qi];
        sk[0] = max_k;
        sx[0] = root_x;
        sw[0] = 0;
        var sp: usize = 1;
        while (sp > 0) {
            sp -= 1;
            const kk = sk[sp];
            const x = sx[sp];
            const w = sw[sp];
            if (kk <= 3) {
                const start_idx = (x >> kk) << kk;
                var end_idx = start_idx + (@as(usize, 1) << (kk + 1)) - 1;
                if (end_idx >= n) end_idx = n;
                var ii = start_idx;
                while (ii < end_idx and st[ii] < qe) : (ii += 1) {
                    if (qs < en[ii]) {
                        hits += 1;
                        const os = if (qs > st[ii]) qs else st[ii];
                        const oe = if (qe < en[ii]) qe else en[ii];
                        cov_sum += oe - os;
                    }
                }
            } else if (w == 0) {
                const y = x - (@as(usize, 1) << (kk - 1));
                sk[sp] = kk;
                sx[sp] = x;
                sw[sp] = 1;
                sp += 1;
                if (y >= n or max_en[y] > qs) {
                    sk[sp] = kk - 1;
                    sx[sp] = y;
                    sw[sp] = 0;
                    sp += 1;
                }
            } else if (x < n and st[x] < qe) {
                if (qs < en[x]) {
                    hits += 1;
                    const os = if (qs > st[x]) qs else st[x];
                    const oe = if (qe < en[x]) qe else en[x];
                    cov_sum += oe - os;
                }
                sk[sp] = kk - 1;
                sx[sp] = x + (@as(usize, 1) << (kk - 1));
                sw[sp] = 0;
                sp += 1;
            }
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ hits, cov_sum });
    try writer.interface.flush();
}
