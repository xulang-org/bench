// Osprey (MIT): benchmarks/cases/mergesort; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Top-down merge sort with alternating split and fresh growable vectors.
// 8 rounds x 2000 values; seed=1+131*t, rank-weighted modular checksum.
// Identical split/merge/push loops in all ports; see tests/bench/osprey/README.md.

const std = @import("std");

const Vec = struct {
    data: []i64,
    len: usize,

    fn init() Vec {
        return .{ .data = &.{}, .len = 0 };
    }

    fn deinit(self: *Vec, alloc: std.mem.Allocator) void {
        if (self.data.len > 0) {
            alloc.free(self.data);
        }
    }

    fn push(self: *Vec, alloc: std.mem.Allocator, v: i64) !void {
        if (self.len == self.data.len) {
            const cap: usize = if (self.data.len == 0) 8 else self.data.len * 2;
            const new_data = try alloc.realloc(self.data, cap);
            self.data = new_data;
        }
        self.data[self.len] = v;
        self.len += 1;
    }
};

fn hashAt(seed: i64, i: i64) i64 {
    return @rem(@rem((seed + i) * 16807, 2147483647) * 16807, 2147483647);
}

fn merge(alloc: std.mem.Allocator, left: *const Vec, right: *const Vec) !Vec {
    var result = Vec.init();
    errdefer result.deinit(alloc);
    var i: usize = 0;
    var j: usize = 0;
    while (i < left.len and j < right.len) {
        if (right.data[j] < left.data[i]) {
            try result.push(alloc, right.data[j]);
            j += 1;
        } else {
            try result.push(alloc, left.data[i]);
            i += 1;
        }
    }
    while (i < left.len) : (i += 1) {
        try result.push(alloc, left.data[i]);
    }
    while (j < right.len) : (j += 1) {
        try result.push(alloc, right.data[j]);
    }
    return result;
}

fn mergeSort(alloc: std.mem.Allocator, xs: *const Vec) !Vec {
    if (xs.len < 2) {
        var result = Vec.init();
        errdefer result.deinit(alloc);
        var i: usize = 0;
        while (i < xs.len) : (i += 1) {
            try result.push(alloc, xs.data[i]);
        }
        return result;
    }
    var evens = Vec.init();
    defer evens.deinit(alloc);
    var odds = Vec.init();
    defer odds.deinit(alloc);
    var i: usize = 0;
    while (i < xs.len) : (i += 2) {
        try evens.push(alloc, xs.data[i]);
    }
    i = 1;
    while (i < xs.len) : (i += 2) {
        try odds.push(alloc, xs.data[i]);
    }
    var left = try mergeSort(alloc, &evens);
    defer left.deinit(alloc);
    var right = try mergeSort(alloc, &odds);
    defer right.deinit(alloc);
    return merge(alloc, &left, &right);
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var total: i64 = 0;
    var t: i64 = 0;
    while (t < 8) : (t += 1) {
        var xs = Vec.init();
        defer xs.deinit(alloc);
        var i: i64 = 0;
        while (i < 2000) : (i += 1) {
            try xs.push(alloc, @rem(hashAt(1 + t * 131, i), 100000));
        }
        var sorted = try mergeSort(alloc, &xs);
        defer sorted.deinit(alloc);
        var weight: i64 = 0;
        var k: usize = 0;
        while (k < sorted.len) : (k += 1) {
            weight = @rem(weight + sorted.data[k] * (@as(i64, @intCast(k)) + 1), 1000000007);
        }
        total = @rem(total + weight, 1000000007);
    }
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
