// Osprey (MIT): benchmarks/cases/josephus; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Josephus survivor, zero-based, n=10000000 and k=7; variable divisor chain.

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 2;
    while (i <= 10000000) : (i += 1) {
        result = @rem(result + 7, i);
    }
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
