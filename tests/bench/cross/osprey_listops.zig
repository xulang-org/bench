// Osprey (MIT): benchmarks/cases/listops; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
const std = @import("std");

fn hashAt(seed: i64, i: i64) i64 {
    return @rem(@rem((seed + i) * 16807, 2147483647) * 16807, 2147483647);
}

fn sumList(xs: []const i64, i: usize) i64 {
    if (i == xs.len) return 0;
    return xs[i] + sumList(xs, i + 1);
}

fn belowList(xs: []const i64, i: usize) i64 {
    if (i == xs.len) return 0;
    const add: i64 = if (xs[i] < 500) 1 else 0;
    return add + belowList(xs, i + 1);
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var total: i64 = 0;
    var t: i64 = 0;
    while (t < 8) : (t += 1) {
        var xs: std.ArrayList(i64) = .empty;
        defer xs.deinit(alloc);
        var i: i64 = 0;
        while (i < 4000) : (i += 1) {
            try xs.append(alloc, @rem(hashAt(1 + t * 131, i), 1000));
        }
        total = @rem(total + sumList(xs.items, 0) + belowList(xs.items, 0), 1000000007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
