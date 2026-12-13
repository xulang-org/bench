const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const mod_v: i64 = 1_000_000_007;
    const prob_bits: u6 = 12;
    const prob_scale: i64 = 4096;
    const rans_l: i64 = 8_388_608;
    const nsym: usize = 64;

    var raw_w: [nsym]i64 = undefined;
    var freq: [nsym]i64 = undefined;
    var cdf: [nsym + 1]i64 = undefined;
    var sym_lut: [4096]usize = undefined;

    var raw_sum: i64 = 0;
    var s: usize = 0;
    while (s < nsym) : (s += 1) {
        const w = @divTrunc(@as(i64, 6400), @as(i64, @intCast(s)) + 4) + 1;
        raw_w[s] = w;
        raw_sum += w;
    }
    var used: i64 = 0;
    s = 0;
    while (s < nsym) : (s += 1) {
        var f = @divTrunc(raw_w[s] * prob_scale, raw_sum);
        if (f < 1) f = 1;
        freq[s] = f;
        used += f;
    }
    freq[0] += prob_scale - used;

    cdf[0] = 0;
    s = 0;
    while (s < nsym) : (s += 1) {
        const c0: usize = @intCast(cdf[s]);
        const c1: usize = @intCast(cdf[s] + freq[s]);
        cdf[s + 1] = @intCast(c1);
        var k: usize = c0;
        while (k < c1) : (k += 1) {
            sym_lut[k] = s;
        }
    }

    const n: usize = 65536;
    const rounds: i64 = 20;
    const src = try alloc.alloc(usize, n);
    defer alloc.free(src);
    const dec = try alloc.alloc(usize, n);
    defer alloc.free(dec);
    const out_bytes = try alloc.alloc(u8, n * 2 + 16);
    defer alloc.free(out_bytes);

    var rng: i64 = 42198765;
    var total_compressed: i64 = 0;
    var ck: i64 = 0;
    var r: i64 = 0;
    while (r < rounds) : (r += 1) {
        var i: usize = 0;
        while (i < n) : (i += 1) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const slot: usize = @intCast((rng >> 10) & 4095);
            if ((i & 31) == 0) {
                src[i] = @intCast((@as(i64, @intCast(slot)) + r) & 63);
            } else {
                src[i] = sym_lut[slot];
            }
        }

        var state: i64 = rans_l;
        var out_len: usize = 0;
        var ib: i64 = @as(i64, @intCast(n)) - 1;
        while (ib >= 0) : (ib -= 1) {
            const sym = src[@intCast(ib)];
            const fs = freq[sym];
            const x_max = ((rans_l >> prob_bits) << 8) * fs;
            while (state >= x_max) {
                out_bytes[out_len] = @truncate(@as(u64, @bitCast(state)));
                out_len += 1;
                state >>= 8;
            }
            state = @divTrunc(state, fs) * prob_scale + cdf[sym] + @rem(state, fs);
        }
        var fb: usize = 0;
        while (fb < 4) : (fb += 1) {
            out_bytes[out_len] = @truncate(@as(u64, @bitCast(state)));
            out_len += 1;
            state >>= 8;
        }
        total_compressed += @intCast(out_len);

        var pos: usize = out_len;
        pos -= 1;
        const b3: i64 = out_bytes[pos];
        pos -= 1;
        const b2: i64 = out_bytes[pos];
        pos -= 1;
        const b1: i64 = out_bytes[pos];
        pos -= 1;
        const b0: i64 = out_bytes[pos];
        var dstate: i64 = (b3 << 24) | (b2 << 16) | (b1 << 8) | b0;

        var round_ck: i64 = 0;
        i = 0;
        while (i < n) : (i += 1) {
            const slot: usize = @intCast(dstate & 4095);
            const sym = sym_lut[slot];
            dec[i] = sym;
            dstate = freq[sym] * (dstate >> prob_bits) + @as(i64, @intCast(slot)) - cdf[sym];
            while (dstate < rans_l) {
                pos -= 1;
                dstate = (dstate << 8) | @as(i64, out_bytes[pos]);
            }
            if (sym != src[i]) return error.Mismatch;
            round_ck = @rem(round_ck * 31 + @as(i64, @intCast(sym)) + 1, mod_v);
        }
        if (pos != 0 or dstate != rans_l) return error.BadState;
        ck = @rem(ck * 131 + round_ck + @as(i64, @intCast(out_len)), mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_compressed, ck });
    try writer.interface.flush();
}
