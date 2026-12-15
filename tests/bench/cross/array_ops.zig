const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var cap: usize = 16;
    var n: usize = 0;
    var a = try alloc.alloc(i64, cap);
    defer alloc.free(a);

    var i: i64 = 0;
    while (i < 2000000) {
        if (n == cap) {
            cap *= 2;
            a = try alloc.realloc(a, cap);
        }
        a[n] = i;
        n += 1;
        i += 1;
    }

    var s: i64 = 0;
    var j: usize = 0;
    while (j < n) {
        s += a[j] & 7;
        j += 1;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
