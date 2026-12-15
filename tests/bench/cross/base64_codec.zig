const std = @import("std");

const b64_table = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

fn b64Val(c: u8) u32 {
    if (c >= 'A' and c <= 'Z') return c - 'A';
    if (c >= 'a' and c <= 'z') return c - 'a' + 26;
    if (c >= '0' and c <= '9') return c - '0' + 52;
    if (c == '+') return 62;
    if (c == '/') return 63;
    return 0;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const base = "The quick brown fox jumps over the lazy dog 0123456789 ABCDEFGHIJKLMNOP";
    const base_len = base.len;
    const payload_len = base_len * 6;
    const payload = try alloc.alloc(u8, payload_len);
    defer alloc.free(payload);
    for (0..6) |i| {
        @memcpy(payload[i * base_len .. (i + 1) * base_len], base);
    }

    const enc_len = (payload_len + 2) / 3 * 4;
    const enc = try alloc.alloc(u8, enc_len);
    defer alloc.free(enc);
    const dec = try alloc.alloc(u8, payload_len);
    defer alloc.free(dec);

    var total: i64 = 0;

    for (0..15000) |i| {
        var di: usize = 0;
        var si: usize = 0;
        while (si < payload_len) : (si += 3) {
            const b0: u32 = payload[si];
            const b1: u32 = payload[si + 1];
            const b2: u32 = payload[si + 2];
            const triple: u32 = (b0 << 16) | (b1 << 8) | b2;
            enc[di] = b64_table[(triple >> 18) & 0x3F];
            enc[di + 1] = b64_table[(triple >> 12) & 0x3F];
            enc[di + 2] = b64_table[(triple >> 6) & 0x3F];
            enc[di + 3] = b64_table[triple & 0x3F];
            di += 4;
        }

        var out_i: usize = 0;
        si = 0;
        while (si < enc_len) : (si += 4) {
            const v0 = b64Val(enc[si]);
            const v1 = b64Val(enc[si + 1]);
            const v2 = b64Val(enc[si + 2]);
            const v3 = b64Val(enc[si + 3]);
            const triple: u32 = (v0 << 18) | (v1 << 12) | (v2 << 6) | v3;
            dec[out_i] = @truncate((triple >> 16) & 0xFF);
            dec[out_i + 1] = @truncate((triple >> 8) & 0xFF);
            dec[out_i + 2] = @truncate(triple & 0xFF);
            out_i += 3;
        }

        total += @as(i64, @intCast(enc_len)) + @as(i64, @intCast(out_i));
        if (i == 0) {
            total += @as(i64, dec[0]) + @as(i64, dec[out_i - 1]);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
