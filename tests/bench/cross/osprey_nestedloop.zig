// Osprey (MIT): benchmarks/cases/nestedloop; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Osprey nestedloop: descending 250^3 modular multiply/adds.
const std = @import("std");

fn loopK(i: i64, j: i64, n: i64, initial: i64) i64 {
    var k: i64 = n;
    var acc: i64 = initial;
    while (k != 0) {
        acc = @rem(acc + i * j * k, 1000000007);
        k -= 1;
    }
    return acc;
}

fn loopJ(i: i64, n: i64, initial: i64) i64 {
    var j: i64 = n;
    var acc: i64 = initial;
    while (j != 0) {
        acc = loopK(i, j, n, acc);
        j -= 1;
    }
    return acc;
}

fn loopI(n: i64) i64 {
    var i: i64 = n;
    var acc: i64 = 0;
    while (i != 0) {
        acc = loopJ(i, n, acc);
        i -= 1;
    }
    return acc;
}

pub fn main(init: std.process.Init) !void {
    const result = loopI(250);
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
