const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var s: i64 = 0;
    var i: i64 = 0;
    while (i < 8000) {
        var j: i64 = 0;
        while (j < 8000) {
            s += (i * j) & 1023;
            j += 1;
        }
        i += 1;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
