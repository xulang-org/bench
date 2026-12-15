// Osprey (MIT): benchmarks/cases/quicksort; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Osprey first-element-pivot quicksort; two partition passes and fresh vectors.
// 8 rounds x 2000 values; seed=1+131*t, rank-weighted modular checksum.
// Identical partition/concatenate/push loops in all ports; see tests/bench/osprey/README.md.

const std = @import("std");

fn hashAt(seed: i64, i: i64) i64 {
    return @rem(@rem((seed + i) * 16807, 2147483647) * 16807, 2147483647);
}

fn quicksort(alloc: std.mem.Allocator, xs: []const i64) !std.ArrayList(i64) {
    if (xs.len == 0) return .empty;
    const pivot = xs[0];
    var below: std.ArrayList(i64) = .empty;
    defer below.deinit(alloc);
    var at_least: std.ArrayList(i64) = .empty;
    defer at_least.deinit(alloc);

    var i: usize = 1;
    while (i < xs.len) : (i += 1) {
        if (xs[i] < pivot) try below.append(alloc, xs[i]);
    }
    i = 1;
    while (i < xs.len) : (i += 1) {
        if (xs[i] >= pivot) try at_least.append(alloc, xs[i]);
    }

    var sorted = try quicksort(alloc, below.items);
    errdefer sorted.deinit(alloc);
    try sorted.append(alloc, pivot);

    var right = try quicksort(alloc, at_least.items);
    defer right.deinit(alloc);
    i = 0;
    while (i < right.items.len) : (i += 1) {
        try sorted.append(alloc, right.items[i]);
    }
    return sorted;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var total: i64 = 0;
    var t: i64 = 0;
    while (t < 8) : (t += 1) {
        var xs: std.ArrayList(i64) = .empty;
        defer xs.deinit(alloc);
        var i: i64 = 0;
        while (i < 2000) : (i += 1) {
            try xs.append(alloc, @rem(hashAt(1 + t * 131, i), 100000));
        }

        var sorted = try quicksort(alloc, xs.items);
        defer sorted.deinit(alloc);

        var weight: i64 = 0;
        var idx: usize = 0;
        while (idx < sorted.items.len) : (idx += 1) {
            weight = @rem(weight + sorted.items[idx] * (@as(i64, @intCast(idx)) + 1), 1000000007);
        }
        total = @rem(total + weight, 1000000007);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
