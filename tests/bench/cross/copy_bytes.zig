const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const n: usize = 1048576;
    const src = try alloc.alloc(i64, n);
    defer alloc.free(src);
    const dst = try alloc.alloc(i64, n);
    defer alloc.free(dst);

    var i: usize = 0;
    while (i < n) : (i += 1) {
        const v: i64 = @intCast(i & 1023);
        src[i] = v;
        dst[i] = v;
    }
    var t: usize = 0;
    while (t < 80) : (t += 1) {
        i = 0;
        while (i < n) : (i += 1) {
            dst[i] = src[i];
        }
    }
    var s: i64 = 0;
    i = 0;
    while (i < n) : (i += 1) {
        s += dst[i];
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
