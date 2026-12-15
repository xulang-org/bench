const std = @import("std");

fn power(base: i64, e: i64, acc: i64) i64 {
    if (e == 0) return acc;
    return power(base, e - 1, @rem(acc * base, 1_000_000_007));
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 1;
    while (i < 1_000_000) : (i += 1) {
        result = @rem(result + power(i, 20, 1), 1_000_000_007);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
