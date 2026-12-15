const std = @import("std");

inline fn rotl32(v: u32, comptime c: u5) u32 {
    return std.math.rotl(u32, v, c);
}

inline fn qr(s: *[16]u32, a: usize, b: usize, c: usize, d: usize) void {
    s[a] +%= s[b];
    s[d] = rotl32(s[d] ^ s[a], 16);
    s[c] +%= s[d];
    s[b] = rotl32(s[b] ^ s[c], 12);
    s[a] +%= s[b];
    s[d] = rotl32(s[d] ^ s[a], 8);
    s[c] +%= s[d];
    s[b] = rotl32(s[b] ^ s[c], 7);
}

pub fn main(init: std.process.Init) !void {
    var s: [16]u32 = undefined;
    var key: [8]u32 = undefined;
    for (0..8) |i| {
        key[i] = @truncate(@as(u64, i) * 16843009);
    }
    const nonce0: u32 = 305419896;
    const nonce1: u32 = 2596069104;
    const nonce2: u32 = 267246505;

    const rounds: usize = 30000;
    var total_sum: u32 = 0;
    for (0..rounds) |block| {
        const blk: u32 = @truncate(block);
        s[0] = 1634760805;
        s[1] = 857760878;
        s[2] = 2036477234;
        s[3] = 1797285236;
        for (0..8) |k| {
            s[4 + k] = key[k] +% blk;
        }
        s[12] = blk;
        s[13] = nonce0;
        s[14] = nonce1;
        s[15] = nonce2;

        for (0..10) |_| {
            qr(&s, 0, 4, 8, 12);
            qr(&s, 1, 5, 9, 13);
            qr(&s, 2, 6, 10, 14);
            qr(&s, 3, 7, 11, 15);
            qr(&s, 0, 5, 10, 15);
            qr(&s, 1, 6, 11, 12);
            qr(&s, 2, 7, 8, 13);
            qr(&s, 3, 4, 9, 14);
        }
        total_sum +%= s[0] +% s[5] +% s[10] +% s[15];
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total_sum});
    try writer.interface.flush();
}
