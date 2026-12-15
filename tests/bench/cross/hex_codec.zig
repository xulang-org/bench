const std = @import("std");

const hex_digits = "0123456789abcdef";

fn hexVal(c: u8) i32 {
    if (c >= '0' and c <= '9') return @intCast(c - '0');
    if (c >= 'a' and c <= 'f') return @intCast(c - 'a' + 10);
    if (c >= 'A' and c <= 'F') return @intCast(c - 'A' + 10);
    return -1;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const base = "The quick brown fox jumps over the lazy dog 0123456789 ABCDEFGHIJKLMNOP";
    const base_len = base.len;
    const payload_len = base_len * 8;

    const payload = try alloc.alloc(u8, payload_len);
    defer alloc.free(payload);
    for (0..8) |i| {
        @memcpy(payload[i * base_len .. (i + 1) * base_len], base);
    }

    var total: i64 = 0;
    const enc = try alloc.alloc(u8, payload_len * 2);
    defer alloc.free(enc);
    const dec = try alloc.alloc(u8, payload_len);
    defer alloc.free(dec);

    for (0..25000) |i| {
        for (0..payload_len) |j| {
            const c = payload[j];
            enc[2 * j] = hex_digits[c >> 4];
            enc[2 * j + 1] = hex_digits[c & 0xF];
        }
        const enc_len = payload_len * 2;

        for (0..payload_len) |j| {
            const hi = hexVal(enc[2 * j]);
            const lo = hexVal(enc[2 * j + 1]);
            dec[j] = @intCast((hi << 4) | lo);
        }
        const dec_len = payload_len;

        total += @intCast(enc_len + dec_len);
        if (i == 0) {
            total += @as(i64, dec[0]) + @as(i64, dec[dec_len - 1]);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
