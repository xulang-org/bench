// Osprey (MIT): benchmarks/cases/isqrt; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Integer Newton iteration, sum floor(sqrt(i)) over 1..1000000.
const std = @import("std");

fn root(n: i64) i64 {
    if (n < 2) return n;
    var x: i64 = n;
    var y: i64 = @divTrunc(x + @divTrunc(n, x), 2);
    while (y < x) {
        x = y;
        y = @divTrunc(x + @divTrunc(n, x), 2);
    }
    return x;
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 1;
    while (i <= 1000000) {
        result += root(i);
        i += 1;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
