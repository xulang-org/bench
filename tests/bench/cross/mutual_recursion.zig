// Osprey (MIT): benchmarks/cases/mutual; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Mutually recursive parity, i%1000 for 1 <= i < 130000.
const std = @import("std");

fn even(n: i64) i64 {
    if (n == 0) return 1;
    return odd(n - 1);
}

fn odd(n: i64) i64 {
    if (n == 0) return 0;
    return even(n - 1);
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 1;
    while (i < 130000) : (i += 1) {
        result += even(@rem(i, 1000));
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
