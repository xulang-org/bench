const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const n: usize = 65536;
    const nxt = try alloc.alloc(i64, n);
    defer alloc.free(nxt);

    for (0..n) |i| {
        const idx: i64 = @intCast(i);
        nxt[i] = ((idx * 7) + 1) & @as(i64, @intCast(n - 1));
    }

    var k: i64 = 0;
    var s: i64 = 0;
    while (s < 20_000_000) : (s += 1) {
        k = nxt[@intCast(k)];
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{k});
    try writer.interface.flush();
}
