const std = @import("std");

fn lowerBoundI64(a: []const i64, v: i64) i64 {
    var lo: usize = 0;
    var hi: usize = a.len;
    while (lo < hi) {
        const mid = lo + ((hi - lo) >> 1);
        if (a[mid] < v) {
            lo = mid + 1;
        } else {
            hi = mid;
        }
    }
    return @intCast(lo);
}

pub fn main(init: std.process.Init) !void {
    const n: usize = 131072;
    const a = try init.gpa.alloc(i64, n);
    defer init.gpa.free(a);

    for (0..n) |i| {
        a[i] = @as(i64, @intCast(i)) * 3;
    }

    var total: i64 = 0;
    var q: i64 = 0;
    while (q < 4000000) : (q += 1) {
        const v = ((q * 1103515245 + 12345) & 0x3FFFF) * 3;
        total += lowerBoundI64(a, v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
