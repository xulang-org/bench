const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const a = try alloc.alloc(i64, 100_000);
    defer alloc.free(a);

    var x: i64 = 12345;
    for (a) |*slot| {
        x = (x * 1103515245 + 12345) & 0x7FFFFFFF;
        slot.* = x;
    }
    std.mem.sort(i64, a, {}, std.sort.asc(i64));

    const ans = a[0] + a[50000] * 2 + a[99999] * 3;
    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{ans});
    try writer.interface.flush();
}
