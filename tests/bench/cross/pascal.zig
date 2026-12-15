// Osprey (MIT): benchmarks/cases/pascal; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Unmemoised Pascal recursion: binomial coefficient C(27,13).
const std = @import("std");

fn binom(n: i64, k: i64) i64 {
    if (k == 0) return 1;
    if (k == n) return 1;
    return binom(n - 1, k - 1) + binom(n - 1, k);
}

pub fn main(init: std.process.Init) !void {
    const result = binom(27, 13);
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
