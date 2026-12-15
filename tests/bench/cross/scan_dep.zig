const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const n: usize = 4096;
    const a = try init.gpa.alloc(i64, n);
    defer init.gpa.free(a);

    for (0..n) |i| {
        a[i] = @intCast(i & 1023);
    }

    var t: usize = 0;
    while (t < 20000) : (t += 1) {
        var i: usize = 1;
        while (i < n) : (i += 1) {
            a[i] = a[i] + (a[i - 1] & 1023);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{a[n - 1]});
    try writer.interface.flush();
}
