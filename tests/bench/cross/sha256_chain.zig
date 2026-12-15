const std = @import("std");

const K = [64]u32{
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
};

fn rotr(x: u32, n: u5) u32 {
    return std.math.rotr(u32, x, n);
}

fn sha256Transform(st: *[8]u32, blk: *const [64]u8) void {
    var w: [64]u32 = undefined;
    for (0..16) |i| {
        w[i] = (@as(u32, blk[i * 4]) << 24) |
            (@as(u32, blk[i * 4 + 1]) << 16) |
            (@as(u32, blk[i * 4 + 2]) << 8) |
            @as(u32, blk[i * 4 + 3]);
    }
    for (16..64) |i| {
        const s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        const s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] +% s0 +% w[i - 7] +% s1;
    }
    var a = st[0];
    var b = st[1];
    var c = st[2];
    var d = st[3];
    var e = st[4];
    var f = st[5];
    var g = st[6];
    var h = st[7];
    for (0..64) |i| {
        const S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        const ch = (e & f) ^ ((~e) & g);
        const t1 = h +% S1 +% ch +% K[i] +% w[i];
        const S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        const maj = (a & b) ^ (a & c) ^ (b & c);
        const t2 = S0 +% maj;
        h = g;
        g = f;
        f = e;
        e = d +% t1;
        d = c;
        c = b;
        b = a;
        a = t1 +% t2;
    }
    st[0] +%= a;
    st[1] +%= b;
    st[2] +%= c;
    st[3] +%= d;
    st[4] +%= e;
    st[5] +%= f;
    st[6] +%= g;
    st[7] +%= h;
}

fn sha256(msg: []const u8, out: *[32]u8) void {
    var st = [8]u32{
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    };
    var blk: [64]u8 = undefined;
    var i: usize = 0;
    while (i + 64 <= msg.len) : (i += 64) {
        sha256Transform(&st, msg[i .. i + 64][0..64]);
    }
    const rem = msg.len - i;
    @memset(&blk, 0);
    @memcpy(blk[0..rem], msg[i .. i + rem]);
    blk[rem] = 0x80;
    const bits: u64 = @as(u64, @intCast(msg.len)) * 8;
    if (rem >= 56) {
        sha256Transform(&st, &blk);
        @memset(&blk, 0);
    }
    for (0..8) |j| {
        blk[63 - j] = @truncate(bits >> @intCast(8 * j));
    }
    sha256Transform(&st, &blk);
    for (0..8) |j| {
        out[j * 4] = @truncate(st[j] >> 24);
        out[j * 4 + 1] = @truncate(st[j] >> 16);
        out[j * 4 + 2] = @truncate(st[j] >> 8);
        out[j * 4 + 3] = @truncate(st[j]);
    }
}

fn hex32(d: *const [32]u8, out: *[64]u8) void {
    const h = "0123456789abcdef";
    for (0..32) |i| {
        out[i * 2] = h[d[i] >> 4];
        out[i * 2 + 1] = h[d[i] & 15];
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const chunk = "The quick brown fox jumps over the lazy dog. 0123456789.";
    const clen = chunk.len;
    const blen = clen * 1024;
    const body = try alloc.alloc(u8, blen);
    defer alloc.free(body);
    for (0..1024) |i| {
        @memcpy(body[i * clen .. (i + 1) * clen], chunk);
    }

    var dig: [32]u8 = undefined;
    var hex: [64]u8 = undefined;
    sha256(body, &dig);
    hex32(&dig, &hex);

    const cat_len = 64 + blen;
    const cat = try alloc.alloc(u8, cat_len);
    defer alloc.free(cat);
    @memcpy(cat[64..cat_len], body);
    for (0..4) |_| {
        @memcpy(cat[0..64], &hex);
        sha256(cat, &dig);
        hex32(&dig, &hex);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{s}\n", .{&hex});
    try writer.interface.flush();
}
