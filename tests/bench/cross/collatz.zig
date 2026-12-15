const std = @import("std");

fn steps(n: i64) i64 {
    if (n == 1) return 0;
    if (@rem(n, 2) == 0) return 1 + steps(@divTrunc(n, 2));
    return 1 + steps(3 * n + 1);
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 1;
    while (i <= 100_000) : (i += 1) {
        result += steps(i);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
