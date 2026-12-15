const std = @import("std");

fn tokenize(src: []const u8, out_count: *i32) i64 {
    const n = src.len;
    var pos: usize = 0;
    var count: i32 = 0;
    var chk: i64 = 0;
    while (pos < n) {
        const c = src[pos];
        if (c == 32 or c == 9 or c == 10 or c == 13) {
            pos += 1;
            continue;
        }
        var t_type: i64 = 0;
        var t_len: i64 = 0;
        if (c == 123) {
            t_type = 1;
            t_len = 1;
            pos += 1;
        } else if (c == 125) {
            t_type = 2;
            t_len = 1;
            pos += 1;
        } else if (c == 91) {
            t_type = 3;
            t_len = 1;
            pos += 1;
        } else if (c == 93) {
            t_type = 4;
            t_len = 1;
            pos += 1;
        } else if (c == 58) {
            t_type = 5;
            t_len = 1;
            pos += 1;
        } else if (c == 44) {
            t_type = 6;
            t_len = 1;
            pos += 1;
        } else if (c == 34) {
            t_type = 7;
            const start = pos;
            pos += 1;
            while (pos < n) {
                const ch = src[pos];
                if (ch == 92) {
                    pos += 2;
                } else if (ch == 34) {
                    pos += 1;
                    break;
                } else {
                    pos += 1;
                }
            }
            t_len = @intCast(pos - start);
        } else if (c == 45 or (c >= 48 and c <= 57)) {
            t_type = 8;
            const start = pos;
            if (c == 45) pos += 1;
            while (pos < n and src[pos] >= 48 and src[pos] <= 57) {
                pos += 1;
            }
            if (pos < n and src[pos] == 46) {
                pos += 1;
                while (pos < n and src[pos] >= 48 and src[pos] <= 57) {
                    pos += 1;
                }
            }
            t_len = @intCast(pos - start);
        } else if (c == 116) {
            t_type = 9;
            t_len = 4;
            pos += 4;
        } else if (c == 102) {
            t_type = 10;
            t_len = 5;
            pos += 5;
        } else if (c == 110) {
            t_type = 11;
            t_len = 4;
            pos += 4;
        } else {
            pos += 1;
            continue;
        }
        count += 1;
        chk = @rem(chk * 37 + t_type * 101 + t_len, 1_000_000_007);
    }
    out_count.* = count;
    return chk;
}

pub fn main(init: std.process.Init) !void {
    const base = "{\"project\":\"Xu\",\"version\":1.0,\"active\":true,\"count\":100,\"flag\":false,\"note\":null,\"data\":[1,2,-3,40]}";
    var full: [1001]u8 = undefined;
    var n: usize = 0;
    for (0..10) |_| {
        @memcpy(full[n .. n + base.len], base);
        n += base.len;
    }
    var count: i32 = 0;
    var total: i64 = 0;
    for (0..1000) |_| {
        const c = tokenize(full[0..n], &count);
        total = @rem(total * 31 + c, 1_000_000_007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
