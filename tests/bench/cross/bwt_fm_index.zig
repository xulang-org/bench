const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1_000_000_007;
    const n: usize = 16384;
    const n_occ: usize = (n / 64) + 1;
    const n_queries: usize = 40000;

    const text = try init.gpa.alloc(i32, n);
    defer init.gpa.free(text);
    const sa = try init.gpa.alloc(i32, n);
    defer init.gpa.free(sa);
    const rk = try init.gpa.alloc(i32, n);
    defer init.gpa.free(rk);
    const tmp_sa = try init.gpa.alloc(i32, n);
    defer init.gpa.free(tmp_sa);
    const tmp_rk = try init.gpa.alloc(i32, n);
    defer init.gpa.free(tmp_rk);
    const cnt = try init.gpa.alloc(i32, n);
    defer init.gpa.free(cnt);
    @memset(cnt, 0);
    const bwt = try init.gpa.alloc(i32, n);
    defer init.gpa.free(bwt);
    const occ = try init.gpa.alloc(i32, n_occ * 5);
    defer init.gpa.free(occ);
    @memset(occ, 0);

    var rng: i64 = 112233445;
    for (0..n - 1) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const ii: i64 = @intCast(i);
        if ((i & 31) < 16) {
            text[i] = 1 + @as(i32, @intCast(((ii >> 1) + (rng & 1)) & 3));
        } else {
            text[i] = 1 + @as(i32, @intCast((rng >> 8) & 3));
        }
    }
    text[n - 1] = 0;

    for (0..n) |i| {
        sa[i] = @intCast(i);
        rk[i] = text[i];
    }

    var k: usize = 1;
    var alpha: usize = 5;
    while (k < n) {
        var p: usize = 0;
        for (n - k..n) |i| {
            tmp_sa[p] = @intCast(i);
            p += 1;
        }
        for (0..n) |i| {
            if (sa[i] >= @as(i32, @intCast(k))) {
                tmp_sa[p] = sa[i] - @as(i32, @intCast(k));
                p += 1;
            }
        }
        @memset(cnt[0..alpha], 0);
        for (0..n) |i| {
            cnt[@intCast(rk[@intCast(tmp_sa[i])])] += 1;
        }
        for (1..alpha) |i| {
            cnt[i] += cnt[i - 1];
        }
        var i: usize = n;
        while (i > 0) {
            i -= 1;
            const s = tmp_sa[i];
            const c: usize = @intCast(rk[@intCast(s)]);
            cnt[c] -= 1;
            sa[@intCast(cnt[c])] = s;
        }
        tmp_rk[@intCast(sa[0])] = 0;
        var classes: usize = 1;
        for (1..n) |idx| {
            const cur: usize = @intCast(sa[idx]);
            const prev: usize = @intCast(sa[idx - 1]);
            const cur2: i32 = if (cur + k < n) rk[cur + k] else -1;
            const prev2: i32 = if (prev + k < n) rk[prev + k] else -1;
            if (rk[cur] != rk[prev] or cur2 != prev2) classes += 1;
            tmp_rk[cur] = @intCast(classes - 1);
        }
        @memcpy(rk, tmp_rk);
        alpha = classes;
        if (alpha == n) break;
        k *= 2;
    }

    var c_tbl: [6]i32 = @splat(0);
    for (0..n) |i| {
        const s: usize = @intCast(sa[i]);
        const ch = if (s == 0) text[n - 1] else text[s - 1];
        bwt[i] = ch;
        c_tbl[@intCast(ch + 1)] += 1;
    }
    for (1..6) |i| {
        c_tbl[i] += c_tbl[i - 1];
    }

    var running: [5]i32 = @splat(0);
    for (0..n) |i| {
        if ((i & 63) == 0) {
            const blk = (i >> 6) * 5;
            for (0..5) |s| occ[blk + s] = running[s];
        }
        running[@intCast(bwt[i])] += 1;
    }
    const blk_end = (n >> 6) * 5;
    for (0..5) |s| occ[blk_end + s] = running[s];

    var pat: [16]i32 = undefined;
    var total_matches: i64 = 0;
    var ck: i64 = 0;
    for (0..n_queries) |qi| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const plen: usize = 8 + @as(usize, @intCast(@rem(rng >> 8, 9)));
        if ((qi & 3) != 0) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const start: usize = @intCast(@rem(rng, @as(i64, @intCast(n - 1 - plen))));
            for (0..plen) |i| pat[i] = text[start + i];
            if ((qi & 7) == 0) pat[plen / 2] = 1 + ((pat[plen / 2] + 1) & 3);
        } else {
            for (0..plen) |i| {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                pat[i] = 1 + @as(i32, @intCast((rng >> 8) & 3));
            }
        }
        var lo: usize = 0;
        var hi: usize = n;
        var pi: usize = plen;
        while (pi > 0 and lo < hi) {
            pi -= 1;
            const ch = pat[pi];
            const chu: usize = @intCast(ch);
            var cnt_l = occ[(lo >> 6) * 5 + chu];
            var idx = lo & ~@as(usize, 63);
            while (idx < lo) : (idx += 1) {
                if (bwt[idx] == ch) cnt_l += 1;
            }
            var cnt_h = occ[(hi >> 6) * 5 + chu];
            idx = hi & ~@as(usize, 63);
            while (idx < hi) : (idx += 1) {
                if (bwt[idx] == ch) cnt_h += 1;
            }
            lo = @intCast(c_tbl[chu] + cnt_l);
            hi = @intCast(c_tbl[chu] + cnt_h);
        }
        const matches: i64 = @as(i64, @intCast(hi)) - @as(i64, @intCast(lo));
        if (matches > 0) {
            total_matches += matches;
            ck = @rem(ck * 31 + matches * 17 + @as(i64, sa[lo]), mod_v);
        } else {
            ck = @rem(ck * 31 + 1, mod_v);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_matches, ck });
    try writer.interface.flush();
}
