const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var s: i64 = 0;
    var i: i64 = 0;
    while (i < 24_000_000) : (i += 1) {
        switch (i & 7) {
            0 => s += 1,
            1 => s += 3,
            2 => s += 5,
            3 => s += 7,
            4 => s += 11,
            5 => s += 13,
            6 => s += 17,
            else => s += 19,
        }
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ s, i });
    try writer.interface.flush();
}
