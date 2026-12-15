// Osprey (MIT): benchmarks/cases/ackermann; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Ackermann(3,10): nested, data-dependent recursion.
const std = @import("std");

fn add(a: i64, b: i64) i64 {
    return a + b;
}

fn sub(a: i64, b: i64) i64 {
    return a - b;
}

fn ack(m: i64, n: i64) i64 {
    if (m == 0) return add(n, 1);
    if (n == 0) return ack(sub(m, 1), 1);
    return ack(sub(m, 1), ack(m, sub(n, 1)));
}

pub fn main(init: std.process.Init) !void {
    const result = ack(3, 10);
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
