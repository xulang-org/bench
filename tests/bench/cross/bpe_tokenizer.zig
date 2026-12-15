const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const n_rules: usize = 64;
    const vocab: usize = 256 + n_rules;
    var left_tok: [64]i64 = undefined;
    var right_tok: [64]i64 = undefined;
    const seeds_l = [32]i64{ 116, 101, 105, 97, 111, 114, 101, 115, 116, 97, 105, 111, 100, 110, 108, 99, 112, 109, 102, 103, 117, 118, 119, 121, 32, 44, 46, 58, 48, 49, 50, 61 };
    const seeds_r = [32]i64{ 104, 32, 110, 110, 110, 101, 114, 32, 105, 116, 115, 114, 32, 100, 101, 111, 114, 97, 111, 101, 115, 101, 104, 32, 116, 32, 32, 32, 48, 48, 48, 32 };

    const pair_rank = try init.gpa.alloc(i64, vocab * vocab);
    defer init.gpa.free(pair_rank);
    @memset(pair_rank, -1);

    var rng: i64 = 13572468;
    for (0..n_rules) |i| {
        const i64_i: i64 = @intCast(i);
        var l: i64 = undefined;
        var r: i64 = undefined;
        if (i < 32) {
            l = seeds_l[i];
            r = seeds_r[i];
        } else {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            l = 256 + @rem(rng, i64_i);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            if ((rng & 1) == 0) {
                r = 97 + @rem(rng >> 4, 26);
            } else {
                r = 256 + @rem(rng >> 4, i64_i);
            }
        }
        while (pair_rank[@as(usize, @intCast(l)) * vocab + @as(usize, @intCast(r))] != -1) {
            r = @rem(r + 1, 256 + i64_i);
            if (r < 32) r = 32;
        }
        left_tok[i] = l;
        right_tok[i] = r;
        pair_rank[@as(usize, @intCast(l)) * vocab + @as(usize, @intCast(r))] = i64_i;
    }

    const n_bytes: usize = 2048;
    const words_str = "the internet and one resting for compiler data : 001020, state. ";
    var corpus: [2048]i64 = undefined;
    var buf: [2048]i64 = undefined;
    var next_buf: [2048]i64 = undefined;
    var dec: [2048]i64 = undefined;
    var stk: [2048]i64 = undefined;

    for (0..n_bytes) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        if (@rem(rng, 5) != 0) {
            corpus[i] = words_str[i & 63];
        } else {
            corpus[i] = 97 + @rem(rng >> 8, 26);
        }
    }

    var total_tokens: i64 = 0;
    var ck: i64 = 0;
    for (0..120) |rep| {
        const rep_i: i64 = @intCast(rep);
        for (0..n_bytes) |i| {
            var b = corpus[(i + rep * 17) & (n_bytes - 1)];
            if ((i & 31) == 0) b = 97 + @rem(b + rep_i, 26);
            buf[i] = b;
        }
        var blen: usize = n_bytes;
        while (blen >= 2) {
            var best_rank: i64 = 999999;
            var best_l: i64 = -1;
            var best_r: i64 = -1;
            for (0..blen - 1) |i| {
                const rk = pair_rank[@as(usize, @intCast(buf[i])) * vocab + @as(usize, @intCast(buf[i + 1]))];
                if (rk >= 0 and rk < best_rank) {
                    best_rank = rk;
                    best_l = buf[i];
                    best_r = buf[i + 1];
                }
            }
            if (best_rank == 999999) break;
            const merged = 256 + best_rank;
            var nlen: usize = 0;
            var i: usize = 0;
            while (i < blen) {
                if (i + 1 < blen and buf[i] == best_l and buf[i + 1] == best_r) {
                    next_buf[nlen] = merged;
                    nlen += 1;
                    i += 2;
                } else {
                    next_buf[nlen] = buf[i];
                    nlen += 1;
                    i += 1;
                }
            }
            for (0..nlen) |j| buf[j] = next_buf[j];
            blen = nlen;
        }
        total_tokens += @as(i64, @intCast(blen));
        var dlen: usize = 0;
        for (0..blen) |i| {
            var sp: usize = 1;
            stk[0] = buf[i];
            while (sp > 0) {
                sp -= 1;
                const t = stk[sp];
                if (t < 256) {
                    dec[dlen] = t;
                    dlen += 1;
                } else {
                    const ri: usize = @intCast(t - 256);
                    stk[sp] = right_tok[ri];
                    stk[sp + 1] = left_tok[ri];
                    sp += 2;
                }
            }
        }
        if (dlen != n_bytes) return error.DecodeLengthMismatch;
        for (0..n_bytes) |i| {
            var orig = corpus[(i + rep * 17) & (n_bytes - 1)];
            if ((i & 31) == 0) orig = 97 + @rem(orig + rep_i, 26);
            if (dec[i] != orig) return error.DecodeContentMismatch;
        }
        var h: i64 = @intCast(blen);
        for (0..blen) |i| h = @rem(h * 131 + buf[i], mod_v);
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_tokens, ck });
    try writer.interface.flush();
}
