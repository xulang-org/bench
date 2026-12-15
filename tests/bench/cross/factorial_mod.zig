// Osprey (MIT): benchmarks/cases/factorial; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Product 1..10000000 modulo 1000000007; dependent multiply/remainder fold.
const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var result: i64 = 1;
    var i: i64 = 1;
    while (i <= 10000000) : (i += 1) {
        result = @rem(result * i, 1000000007);
    }
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
