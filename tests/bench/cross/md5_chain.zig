const std = @import("std");

inline fn ff(a: *u32, b: u32, c: u32, d: u32, xk: u32, s: u5, t: u32) void {
    a.* +%= ((b & c) | (~b & d)) +% xk +% t;
    a.* = std.math.rotl(u32, a.*, s) +% b;
}

inline fn gg(a: *u32, b: u32, c: u32, d: u32, xk: u32, s: u5, t: u32) void {
    a.* +%= ((b & d) | (c & ~d)) +% xk +% t;
    a.* = std.math.rotl(u32, a.*, s) +% b;
}

inline fn hh(a: *u32, b: u32, c: u32, d: u32, xk: u32, s: u5, t: u32) void {
    a.* +%= (b ^ c ^ d) +% xk +% t;
    a.* = std.math.rotl(u32, a.*, s) +% b;
}

inline fn ii(a: *u32, b: u32, c: u32, d: u32, xk: u32, s: u5, t: u32) void {
    a.* +%= (c ^ (b | ~d)) +% xk +% t;
    a.* = std.math.rotl(u32, a.*, s) +% b;
}

fn md5Step(state: *[4]u32, block: *const [64]u8) void {
    var a = state[0];
    var b = state[1];
    var c = state[2];
    var d = state[3];

    var x: [16]u32 = undefined;
    for (0..16) |i| {
        x[i] = @as(u32, block[i * 4]) |
            (@as(u32, block[i * 4 + 1]) << 8) |
            (@as(u32, block[i * 4 + 2]) << 16) |
            (@as(u32, block[i * 4 + 3]) << 24);
    }

    ff(&a, b, c, d, x[0], 7, 0xd76aa478);
    ff(&d, a, b, c, x[1], 12, 0xe8c7b756);
    ff(&c, d, a, b, x[2], 17, 0x242070db);
    ff(&b, c, d, a, x[3], 22, 0xc1bdceee);
    ff(&a, b, c, d, x[4], 7, 0xf57c0faf);
    ff(&d, a, b, c, x[5], 12, 0x4787c62a);
    ff(&c, d, a, b, x[6], 17, 0xa8304613);
    ff(&b, c, d, a, x[7], 22, 0xfd469501);
    ff(&a, b, c, d, x[8], 7, 0x698098d8);
    ff(&d, a, b, c, x[9], 12, 0x8b44f7af);
    ff(&c, d, a, b, x[10], 17, 0xffff5bb1);
    ff(&b, c, d, a, x[11], 22, 0x895cd7be);
    ff(&a, b, c, d, x[12], 7, 0x6b901122);
    ff(&d, a, b, c, x[13], 12, 0xfd987193);
    ff(&c, d, a, b, x[14], 17, 0xa679438e);
    ff(&b, c, d, a, x[15], 22, 0x49b40821);

    gg(&a, b, c, d, x[1], 5, 0xf61e2562);
    gg(&d, a, b, c, x[6], 9, 0xc040b340);
    gg(&c, d, a, b, x[11], 14, 0x265e5a51);
    gg(&b, c, d, a, x[0], 20, 0xe9b6c7aa);
    gg(&a, b, c, d, x[5], 5, 0xd62f105d);
    gg(&d, a, b, c, x[10], 9, 0x02441453);
    gg(&c, d, a, b, x[15], 14, 0xd8a1e681);
    gg(&b, c, d, a, x[4], 20, 0xe7d3fbc8);
    gg(&a, b, c, d, x[9], 5, 0x21e1cde6);
    gg(&d, a, b, c, x[14], 9, 0xc33707d6);
    gg(&c, d, a, b, x[3], 14, 0xf4d50d87);
    gg(&b, c, d, a, x[8], 20, 0x455a14ed);
    gg(&a, b, c, d, x[13], 5, 0xa9e3e905);
    gg(&d, a, b, c, x[2], 9, 0xfcefa3f8);
    gg(&c, d, a, b, x[7], 14, 0x676f02d9);
    gg(&b, c, d, a, x[12], 20, 0x8d2a4c8a);

    hh(&a, b, c, d, x[5], 4, 0xfffa3942);
    hh(&d, a, b, c, x[8], 11, 0x8771f681);
    hh(&c, d, a, b, x[11], 16, 0x6d9d6122);
    hh(&b, c, d, a, x[14], 23, 0xfde5380c);
    hh(&a, b, c, d, x[1], 4, 0xa4beea44);
    hh(&d, a, b, c, x[4], 11, 0x4bdecfa9);
    hh(&c, d, a, b, x[7], 16, 0xf6bb4b60);
    hh(&b, c, d, a, x[10], 23, 0xbebfbc70);
    hh(&a, b, c, d, x[13], 4, 0x289b7ec6);
    hh(&d, a, b, c, x[0], 11, 0xeaa127fa);
    hh(&c, d, a, b, x[3], 16, 0xd4ef3085);
    hh(&b, c, d, a, x[6], 23, 0x04881d05);
    hh(&a, b, c, d, x[9], 4, 0xd9d4d039);
    hh(&d, a, b, c, x[12], 11, 0xe6db99e5);
    hh(&c, d, a, b, x[15], 16, 0x1fa27cf8);
    hh(&b, c, d, a, x[2], 23, 0xc4ac5665);

    ii(&a, b, c, d, x[0], 6, 0xf4292244);
    ii(&d, a, b, c, x[7], 10, 0x432aff97);
    ii(&c, d, a, b, x[14], 15, 0xab9423a7);
    ii(&b, c, d, a, x[5], 21, 0xfc93a039);
    ii(&a, b, c, d, x[12], 6, 0x655b59c3);
    ii(&d, a, b, c, x[3], 10, 0x8f0ccc92);
    ii(&c, d, a, b, x[10], 15, 0xffeff47d);
    ii(&b, c, d, a, x[1], 21, 0x85845dd1);
    ii(&a, b, c, d, x[8], 6, 0x6fa87e4f);
    ii(&d, a, b, c, x[15], 10, 0xfe2ce6e0);
    ii(&c, d, a, b, x[6], 15, 0xa3014314);
    ii(&b, c, d, a, x[13], 21, 0x4e0811a1);
    ii(&a, b, c, d, x[4], 6, 0xf7537e82);
    ii(&d, a, b, c, x[11], 10, 0xbd3af235);
    ii(&c, d, a, b, x[2], 15, 0x2ad7d2bb);
    ii(&b, c, d, a, x[9], 21, 0xeb86d391);

    state[0] +%= a;
    state[1] +%= b;
    state[2] +%= c;
    state[3] +%= d;
}

fn md5Sum(msg: []const u8, out_hex: *[32]u8) void {
    var state = [4]u32{ 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476 };
    const bit_len: u64 = @as(u64, msg.len) * 8;
    const padded_len = ((msg.len + 8) / 64 + 1) * 64;
    var buf: [128]u8 = @splat(0);
    @memcpy(buf[0..msg.len], msg);
    buf[msg.len] = 0x80;
    std.mem.writeInt(u64, buf[padded_len - 8 ..][0..8], bit_len, .little);

    var i: usize = 0;
    while (i < padded_len) : (i += 64) {
        md5Step(&state, buf[i..][0..64]);
    }

    const hex_digits = "0123456789abcdef";
    for (0..4) |idx| {
        const v = state[idx];
        out_hex[idx * 8 + 0] = hex_digits[(v >> 4) & 0xF];
        out_hex[idx * 8 + 1] = hex_digits[v & 0xF];
        out_hex[idx * 8 + 2] = hex_digits[(v >> 12) & 0xF];
        out_hex[idx * 8 + 3] = hex_digits[(v >> 8) & 0xF];
        out_hex[idx * 8 + 4] = hex_digits[(v >> 20) & 0xF];
        out_hex[idx * 8 + 5] = hex_digits[(v >> 16) & 0xF];
        out_hex[idx * 8 + 6] = hex_digits[(v >> 28) & 0xF];
        out_hex[idx * 8 + 7] = hex_digits[(v >> 24) & 0xF];
    }
}

pub fn main(init: std.process.Init) !void {
    const initial = "The quick brown fox jumps over the lazy dog";
    var h: [64]u8 = @splat(0);
    @memcpy(h[0..initial.len], initial);
    var cur_len: usize = initial.len;

    var i: usize = 0;
    while (i < 100000) : (i += 1) {
        md5Sum(h[0..cur_len], h[0..32]);
        cur_len = 32;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{s}\n", .{h[0..32]});
    try writer.interface.flush();
}
