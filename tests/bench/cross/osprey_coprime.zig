// Osprey (MIT): benchmarks/cases/coprime; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Osprey coprime: 2000x2000 grid, recursive Euclidean GCD.

const std = @import("std");

fn gcd(a: i64, b: i64) i64 {
    if (b == 0) return a;
    return gcd(b, @rem(a, b));
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 2000;
    while (i > 0) : (i -= 1) {
        var j: i64 = 2000;
        while (j > 0) : (j -= 1) {
            if (gcd(i, j) == 1) result += 1;
        }
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
