// Osprey (MIT): benchmarks/cases/gcdsum; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Recursive Euclidean GCD: sum gcd(i,1234567), 1 <= i < 2000000.
const std = @import("std");

fn gcd(a: i64, b: i64) i64 {
    if (b == 0) return a;
    return gcd(b, @rem(a, b));
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 1;
    while (i < 2000000) {
        result += gcd(i, 1234567);
        i += 1;
    }
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
