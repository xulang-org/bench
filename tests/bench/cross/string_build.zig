const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var cap: usize = 16;
    var n: usize = 0;
    var s = try init.gpa.alloc(u8, cap);
    defer init.gpa.free(s);

    var i: i64 = 0;
    while (i < 100000) : (i += 1) {
        if (n + 10 + 1 > cap) {
            cap *= 2;
            s = try init.gpa.realloc(s, cap);
        }
        @memcpy(s[n .. n + 10], "0123456789");
        n += 10;
    }

    var c: i64 = 0;
    var j: usize = 0;
    while (j < n) : (j += 1) {
        c += s[j];
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ c, n });
    try writer.interface.flush();
}
