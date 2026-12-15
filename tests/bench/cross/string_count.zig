const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var pool: [32][]u8 = undefined;
    for (0..32) |si| {
        const n = 8 + (si % 24);
        pool[si] = try init.gpa.alloc(u8, n);
        for (0..n) |j| {
            pool[si][j] = @intCast(97 + ((j + si) % 3));
        }
    }
    defer {
        for (0..32) |si| init.gpa.free(pool[si]);
    }

    var state: i64 = 1;
    var total: i64 = 0;
    var i: usize = 0;
    while (i < 1000000) : (i += 1) {
        state = (state * 1103515245 + 12345) & 2147483647;
        const idx: usize = @intCast((state >> 16) & 31);
        const needle: u8 = @intCast(97 + ((state >> 8) & 1));
        const s = pool[idx];
        var count: i64 = 0;
        for (s) |ch| {
            if (ch == needle) count += 1;
        }
        total += count;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
