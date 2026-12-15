const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var s: f64 = 0.0;
    var i: i64 = 0;
    while (i < 20000000) : (i += 1) {
        s += @floatFromInt(i & 1023);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{@as(i64, @intFromFloat(s))});
    try writer.interface.flush();
}
