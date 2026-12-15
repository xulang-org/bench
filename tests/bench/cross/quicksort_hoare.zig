const std = @import("std");

fn qsortHoare(a: []i64, low: isize, high: isize) void {
    if (low >= high) return;
    const pivot = a[@intCast(@divTrunc(low + high, 2))];
    var i = low;
    var j = high;
    while (i <= j) {
        while (a[@intCast(i)] < pivot) i += 1;
        while (a[@intCast(j)] > pivot) j -= 1;
        if (i <= j) {
            std.mem.swap(i64, &a[@intCast(i)], &a[@intCast(j)]);
            i += 1;
            j -= 1;
        }
    }
    if (low < j) qsortHoare(a, low, j);
    if (i < high) qsortHoare(a, i, high);
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const arr = try alloc.alloc(i64, 100_000);
    defer alloc.free(arr);

    var checksum: i64 = 0;
    var round: i64 = 0;
    while (round < 5) : (round += 1) {
        var seed: i64 = 123456789 + round * 1013904223;
        for (0..100_000) |k| {
            seed = @rem(seed * 1664525 + 1013904223, 2147483647);
            arr[k] = seed;
        }
        qsortHoare(arr, 0, 99999);
        for (0..100_000) |i| {
            checksum = @rem(checksum * 31 + arr[i], 1_000_000_007);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{checksum});
    try writer.interface.flush();
}
