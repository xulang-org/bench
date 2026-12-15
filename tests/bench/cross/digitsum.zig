// Osprey (MIT): benchmarks/cases/digitsum; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Recursive decimal digit sums, summed over 1..2000000.
const std = @import("std");

fn digitSum(n: i64) i64 {
    if (n < 10) return n;
    return @rem(n, 10) + digitSum(@divTrunc(n, 10));
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 1;
    while (i <= 2000000) {
        result += digitSum(i);
        i += 1;
    }
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
