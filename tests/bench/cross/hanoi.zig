// Osprey (MIT): benchmarks/cases/hanoi; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Accumulator-threaded double recursion for 25 Hanoi disks; count moves.

const std = @import("std");

fn moves(n: i64, acc: i64) i64 {
    if (n == 0) return acc;
    return moves(n - 1, moves(n - 1, acc) + 1);
}

pub fn main(init: std.process.Init) !void {
    const result = moves(25, 0);
    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
