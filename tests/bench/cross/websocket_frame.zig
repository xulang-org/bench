const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

pub fn main(init: std.process.Init) !void {
    var s_fin: [80]i64 = undefined;
    var s_op: [80]i64 = undefined;
    var s_m0: [80]i64 = undefined;
    var s_m1: [80]i64 = undefined;
    var s_m2: [80]i64 = undefined;
    var s_m3: [80]i64 = undefined;
    var s_len: [80]i64 = undefined;
    var s_seed: [80]i64 = undefined;

    var rng: i64 = 987654321;
    for (0..80) |i| {
        const tier = i % 4;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const ln: i64 = if (tier == 0)
            13 + @rem(rng, 90)
        else if (tier == 1)
            126 + @rem(rng, 300)
        else if (tier == 2)
            500 + @rem(rng, 1500)
        else
            2000 + @rem(rng, 2048);
        const fin: i64 = if (i % 5 != 0) 1 else 0;
        const op: i64 = if ((i & 1) == 0) 2 else 1;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        s_m0[i] = (rng >> 8) & 255;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        s_m1[i] = (rng >> 8) & 255;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        s_m2[i] = (rng >> 8) & 255;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        s_m3[i] = (rng >> 8) & 255;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        s_seed[i] = (rng >> 4) & 255;
        s_fin[i] = fin;
        s_op[i] = op;
        s_len[i] = ln;
    }

    var wire_cap: usize = 262144;
    var wire = try init.gpa.alloc(i64, wire_cap);
    defer init.gpa.free(wire);
    var total_bytes: i64 = 0;
    var ck: i64 = 0;

    var rnd: i64 = 0;
    while (rnd < 180) : (rnd += 1) {
        var wlen: usize = 0;
        for (0..80) |idx| {
            const fin = s_fin[idx];
            const op = s_op[idx];
            const ln = s_len[idx];
            const seed = s_seed[idx];
            const m0 = (s_m0[idx] + rnd) & 255;
            const m1 = (s_m1[idx] + @as(i64, @intCast(idx))) & 255;
            const m2 = s_m2[idx];
            const m3 = s_m3[idx];
            const ln_u: usize = @intCast(ln);
            if (wlen + ln_u + 16 > wire_cap) {
                wire_cap *= 2;
                wire = try init.gpa.realloc(wire, wire_cap);
            }
            wire[wlen] = ((fin & 1) << 7) | (op & 15);
            wlen += 1;
            if (ln <= 125) {
                wire[wlen] = 128 | ln;
                wlen += 1;
            } else {
                wire[wlen] = 128 | 126;
                wire[wlen + 1] = (ln >> 8) & 255;
                wire[wlen + 2] = ln & 255;
                wlen += 3;
            }
            wire[wlen] = m0;
            wire[wlen + 1] = m1;
            wire[wlen + 2] = m2;
            wire[wlen + 3] = m3;
            wlen += 4;
            var j: i64 = 0;
            while (j < ln) : (j += 1) {
                const pb = (seed + j * 17 + rnd * 3) & 255;
                const rem = j & 3;
                const mk = if (rem == 1) m1 else if (rem == 2) m2 else if (rem == 3) m3 else m0;
                wire[wlen] = pb ^ mk;
                wlen += 1;
            }
        }

        var pos: usize = 0;
        while (pos < wlen) {
            const b0 = wire[pos];
            const b1 = wire[pos + 1];
            pos += 2;
            const fin = (b0 >> 7) & 1;
            const op = b0 & 15;
            const masked = (b1 >> 7) & 1;
            var plen = b1 & 127;
            if (plen == 126) {
                plen = (wire[pos] << 8) | wire[pos + 1];
                pos += 2;
            }
            var m0: i64 = 0;
            var m1: i64 = 0;
            var m2: i64 = 0;
            var m3: i64 = 0;
            if (masked != 0) {
                m0 = wire[pos];
                m1 = wire[pos + 1];
                m2 = wire[pos + 2];
                m3 = wire[pos + 3];
                pos += 4;
            }
            var fh = @rem(fin * 17 + op, MOD_V);
            const plen_u: usize = @intCast(plen);
            for (0..plen_u) |j| {
                const rem = j & 3;
                const mk = if (rem == 1) m1 else if (rem == 2) m2 else if (rem == 3) m3 else m0;
                const ch = wire[pos + j] ^ mk;
                fh = @rem(fh * 131 + ch, MOD_V);
            }
            pos += plen_u;
            total_bytes += plen;
            ck = @rem(ck * 31 + fh, MOD_V);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_bytes, ck });
    try writer.interface.flush();
}
