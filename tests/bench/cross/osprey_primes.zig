const std = @import("std");

fn hasFactor(n: i64, d: i64) i64 {
    if (d * d > n) return 0;
    if (@rem(n, d) == 0) return 1;
    return hasFactor(n, d + 1);
}

fn isPrime(n: i64) i64 {
    if (n < 2) return 0;
    return 1 - hasFactor(n, 2);
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var n: i64 = 2;
    while (n < 200000) : (n += 1) {
        if (isPrime(n) != 0) result += 1;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
