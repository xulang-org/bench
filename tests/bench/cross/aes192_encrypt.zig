const std = @import("std");

const Cipher = struct {
    nr: usize,
    rk_len: usize,
    rk: [240]i64,
    sbox: [256]i64,
    inv: [256]i64,
};

fn xtime(a: i64) i64 {
    const x: i64 = a & 255;
    var r: i64 = (x << 1) & 255;
    if ((x & 128) != 0) {
        r ^= 27;
    }
    return r;
}

fn rotl8(x: i64, n: u6) i64 {
    return ((x << n) | (x >> (8 - n))) & 255;
}

fn makeSbox() [256]i64 {
    var sbox: [256]i64 = @splat(0);
    var p: i64 = 1;
    var q: i64 = 1;
    var done: i64 = 0;
    while (done == 0) {
        const old: i64 = p;
        var hi: i64 = 0;
        if ((old & 128) != 0) {
            hi = 27;
        }
        p = (old ^ ((old << 1) & 255) ^ hi) & 255;
        q = (q ^ ((q << 1) & 255)) & 255;
        q = (q ^ ((q << 2) & 255)) & 255;
        q = (q ^ ((q << 4) & 255)) & 255;
        if ((q & 128) != 0) {
            q ^= 9;
        }
        q = q & 255;
        const xformed: i64 = q ^ rotl8(q, 1) ^ rotl8(q, 2) ^ rotl8(q, 3) ^ rotl8(q, 4);
        sbox[@intCast(p)] = (xformed ^ 99) & 255;
        if (p == 1) {
            done = 1;
        }
    }
    sbox[0] = 99;
    return sbox;
}

fn rcon(n: i64) i64 {
    var c: i64 = 1;
    var i: i64 = 1;
    while (i < n) : (i += 1) {
        c = xtime(c);
    }
    return c;
}

fn expandKey(key: []const i64, sbox: *const [256]i64, w: *[240]i64) usize {
    const nk: usize = key.len / 4;
    if (nk == 0) return 0;
    var nr: usize = 10;
    if (nk == 6) nr = 12;
    if (nk == 8) nr = 14;
    var w_len: usize = 0;
    for (key) |k| {
        w[w_len] = k & 255;
        w_len += 1;
    }
    var i: usize = nk;
    const total: usize = 4 * (nr + 1);
    while (i < total) : (i += 1) {
        var t0: i64 = w[(i - 1) * 4];
        var t1: i64 = w[(i - 1) * 4 + 1];
        var t2: i64 = w[(i - 1) * 4 + 2];
        var t3: i64 = w[(i - 1) * 4 + 3];
        var rot = false;
        var sub = false;
        var rc: i64 = 0;
        if (nk == 4) {
            if (i % 4 == 0) {
                rot = true;
                rc = @intCast(i / 4);
            }
        }
        if (nk == 6) {
            if (i % 6 == 0) {
                rot = true;
                rc = @intCast(i / 6);
            }
        }
        if (nk == 8) {
            if (i % 8 == 0) {
                rot = true;
                rc = @intCast(i / 8);
            }
            if (i % 8 == 4) {
                sub = true;
            }
        }
        if (rot) {
            const tmp: i64 = t0;
            t0 = (sbox[@intCast(t1)] ^ rcon(rc)) & 255;
            t1 = sbox[@intCast(t2)] & 255;
            t2 = sbox[@intCast(t3)] & 255;
            t3 = sbox[@intCast(tmp)] & 255;
        } else if (sub) {
            t0 = sbox[@intCast(t0)] & 255;
            t1 = sbox[@intCast(t1)] & 255;
            t2 = sbox[@intCast(t2)] & 255;
            t3 = sbox[@intCast(t3)] & 255;
        }
        const base: usize = (i - nk) * 4;
        const b0: i64 = w[base];
        const b1: i64 = w[base + 1];
        const b2: i64 = w[base + 2];
        const b3: i64 = w[base + 3];
        w[w_len] = (b0 ^ t0) & 255;
        w[w_len + 1] = (b1 ^ t1) & 255;
        w[w_len + 2] = (b2 ^ t2) & 255;
        w[w_len + 3] = (b3 ^ t3) & 255;
        w_len += 4;
    }
    return w_len;
}

fn shiftRows(s: *[16]i64) void {
    const t: i64 = s[1];
    s[1] = s[5];
    s[5] = s[9];
    s[9] = s[13];
    s[13] = t;
    const t0: i64 = s[2];
    const t1: i64 = s[6];
    s[2] = s[10];
    s[6] = s[14];
    s[10] = t0;
    s[14] = t1;
    const t3: i64 = s[15];
    s[15] = s[11];
    s[11] = s[7];
    s[7] = s[3];
    s[3] = t3;
}

fn invShiftRows(s: *[16]i64) void {
    const t: i64 = s[13];
    s[13] = s[9];
    s[9] = s[5];
    s[5] = s[1];
    s[1] = t;
    const t0: i64 = s[2];
    const t1: i64 = s[6];
    s[2] = s[10];
    s[6] = s[14];
    s[10] = t0;
    s[14] = t1;
    const t3: i64 = s[3];
    s[3] = s[7];
    s[7] = s[11];
    s[11] = s[15];
    s[15] = t3;
}

fn load16(src: *const [16]i64) [16]i64 {
    var s: [16]i64 = undefined;
    for (0..16) |i| {
        s[i] = src[i] & 255;
    }
    return s;
}

fn encrypt(c: *const Cipher, src: *const [16]i64) [16]i64 {
    var s = load16(src);
    for (0..16) |i| {
        s[i] = (s[i] ^ (c.rk[i] & 255)) & 255;
    }
    var r: usize = 1;
    while (r < c.nr) : (r += 1) {
        for (0..16) |i| {
            s[i] = c.sbox[@intCast(s[i] & 255)] & 255;
        }
        shiftRows(&s);
        for (0..4) |col| {
            const mi: usize = 4 * col;
            const s0: i64 = s[mi] & 255;
            const s1: i64 = s[mi + 1] & 255;
            const s2: i64 = s[mi + 2] & 255;
            const s3: i64 = s[mi + 3] & 255;
            var t0: i64 = (s0 << 1) & 255;
            if ((s0 & 128) != 0) t0 ^= 27;
            var t1: i64 = (s1 << 1) & 255;
            if ((s1 & 128) != 0) t1 ^= 27;
            var t2: i64 = (s2 << 1) & 255;
            if ((s2 & 128) != 0) t2 ^= 27;
            var t3: i64 = (s3 << 1) & 255;
            if ((s3 & 128) != 0) t3 ^= 27;
            s[mi] = (t0 ^ (t1 ^ s1) ^ s2 ^ s3) & 255;
            s[mi + 1] = (s0 ^ t1 ^ (t2 ^ s2) ^ s3) & 255;
            s[mi + 2] = (s0 ^ s1 ^ t2 ^ (t3 ^ s3)) & 255;
            s[mi + 3] = ((t0 ^ s0) ^ s1 ^ s2 ^ t3) & 255;
        }
        const off: usize = r * 16;
        for (0..16) |i| {
            s[i] = (s[i] ^ (c.rk[off + i] & 255)) & 255;
        }
    }
    for (0..16) |i| {
        s[i] = c.sbox[@intCast(s[i] & 255)] & 255;
    }
    shiftRows(&s);
    const last: usize = c.nr * 16;
    for (0..16) |i| {
        s[i] = (s[i] ^ (c.rk[last + i] & 255)) & 255;
    }
    return s;
}

fn decrypt(c: *const Cipher, src: *const [16]i64) [16]i64 {
    var s = load16(src);
    const last: usize = c.nr * 16;
    for (0..16) |i| {
        s[i] = (s[i] ^ (c.rk[last + i] & 255)) & 255;
    }
    invShiftRows(&s);
    for (0..16) |i| {
        s[i] = c.inv[@intCast(s[i] & 255)] & 255;
    }
    var r: usize = c.nr - 1;
    while (r > 0) : (r -= 1) {
        const off: usize = r * 16;
        for (0..16) |i| {
            s[i] = (s[i] ^ (c.rk[off + i] & 255)) & 255;
        }
        for (0..4) |col| {
            const mi: usize = 4 * col;
            const s0: i64 = s[mi] & 255;
            const s1: i64 = s[mi + 1] & 255;
            const s2: i64 = s[mi + 2] & 255;
            const s3: i64 = s[mi + 3] & 255;
            var a2: i64 = (s0 << 1) & 255;
            if ((s0 & 128) != 0) a2 ^= 27;
            var a4: i64 = (a2 << 1) & 255;
            if ((a2 & 128) != 0) a4 ^= 27;
            var a8: i64 = (a4 << 1) & 255;
            if ((a4 & 128) != 0) a8 ^= 27;
            var b2: i64 = (s1 << 1) & 255;
            if ((s1 & 128) != 0) b2 ^= 27;
            var b4: i64 = (b2 << 1) & 255;
            if ((b2 & 128) != 0) b4 ^= 27;
            var b8: i64 = (b4 << 1) & 255;
            if ((b4 & 128) != 0) b8 ^= 27;
            var z2: i64 = (s2 << 1) & 255;
            if ((s2 & 128) != 0) z2 ^= 27;
            var z4: i64 = (z2 << 1) & 255;
            if ((z2 & 128) != 0) z4 ^= 27;
            var z8: i64 = (z4 << 1) & 255;
            if ((z4 & 128) != 0) z8 ^= 27;
            var d2: i64 = (s3 << 1) & 255;
            if ((s3 & 128) != 0) d2 ^= 27;
            var d4: i64 = (d2 << 1) & 255;
            if ((d2 & 128) != 0) d4 ^= 27;
            var d8: i64 = (d4 << 1) & 255;
            if ((d4 & 128) != 0) d8 ^= 27;
            s[mi] = (a8 ^ a4 ^ a2 ^ b8 ^ b2 ^ s1 ^ z8 ^ z4 ^ s2 ^ d8 ^ s3) & 255;
            s[mi + 1] = (a8 ^ s0 ^ b8 ^ b4 ^ b2 ^ z8 ^ z2 ^ s2 ^ d8 ^ d4 ^ s3) & 255;
            s[mi + 2] = (a8 ^ a4 ^ s0 ^ b8 ^ s1 ^ z8 ^ z4 ^ z2 ^ d8 ^ d2 ^ s3) & 255;
            s[mi + 3] = (a8 ^ a2 ^ s0 ^ b8 ^ b4 ^ s1 ^ z8 ^ s2 ^ d8 ^ d4 ^ d2) & 255;
        }
        invShiftRows(&s);
        for (0..16) |i| {
            s[i] = c.inv[@intCast(s[i] & 255)] & 255;
        }
    }
    for (0..16) |i| {
        s[i] = (s[i] ^ (c.rk[i] & 255)) & 255;
    }
    return s;
}

fn newCipher(key: []const i64) Cipher {
    const sbox = makeSbox();
    var inv: [256]i64 = @splat(0);
    for (0..256) |i| {
        inv[@intCast(sbox[i])] = @intCast(i);
    }
    var rk: [240]i64 = @splat(0);
    const rk_len = expandKey(key, &sbox, &rk);
    return .{
        .nr = key.len / 4 + 6,
        .rk_len = rk_len,
        .rk = rk,
        .sbox = sbox,
        .inv = inv,
    };
}

fn aesBench(io: std.Io, comptime bits: usize, comptime op: u8) !void {
    const key_len = bits / 8;
    var key: [key_len]i64 = undefined;
    for (0..key_len) |i| {
        key[i] = @intCast(i);
    }
    var block: [16]i64 = undefined;
    for (0..16) |i| {
        block[i] = @intCast(i * 17);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);

    if (op == 2) {
        var sum: i64 = 0;
        for (0..10000) |i| {
            key[0] = @intCast(i & 255);
            const c = newCipher(&key);
            sum += c.rk[c.rk_len - 16 + (i & 15)];
        }
        try writer.interface.print("{d}\n", .{sum});
    } else {
        const c = newCipher(&key);
        for (0..100000) |_| {
            block = if (op == 0) encrypt(&c, &block) else decrypt(&c, &block);
        }
        const digits = "0123456789abcdef";
        var hex: [32]u8 = undefined;
        for (0..16) |i| {
            const b: usize = @intCast(block[i] & 255);
            hex[i * 2] = digits[(b >> 4) & 15];
            hex[i * 2 + 1] = digits[b & 15];
        }
        try writer.interface.print("{s}\n", .{&hex});
    }
    try writer.interface.flush();
}

pub fn main(init: std.process.Init) !void {
    try aesBench(init.io, 192, 0);
}
