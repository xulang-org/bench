const std = @import("std");

fn bump(x: i64) i64 {
    return x + 1;
}

pub fn main(init: std.process.Init) !void {
    const f: *const fn (i64) i64 = &bump;
    var s: i64 = 0;
    var i: i64 = 0;
    while (i < 8000000) : (i += 1) {
        s += f(i & 7);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
