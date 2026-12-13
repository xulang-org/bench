const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const n: usize = 250;
    const nn: usize = n * n;

    const a = try alloc.alloc(i64, nn);
    defer alloc.free(a);
    const b = try alloc.alloc(i64, nn);
    defer alloc.free(b);
    const c = try alloc.alloc(i64, nn);
    defer alloc.free(c);
    @memset(c, 0);

    var i: usize = 0;
    while (i < n) : (i += 1) {
        var j: usize = 0;
        while (j < n) : (j += 1) {
            const ii: i64 = @intCast(i);
            const jj: i64 = @intCast(j);
            a[i * n + j] = (ii * 31 + jj * 7) & 1023;
            b[i * n + j] = (ii * 17 + jj * 13) & 1023;
        }
    }

    i = 0;
    while (i < n) : (i += 1) {
        var k: usize = 0;
        while (k < n) : (k += 1) {
            const aik = a[i * n + k];
            var j: usize = 0;
            while (j < n) : (j += 1) {
                c[i * n + j] += aik * b[k * n + j];
            }
        }
    }

    var s: i64 = 0;
    for (c) |v| s += v;

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
