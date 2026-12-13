const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    var m = std.AutoHashMap(i64, i64).init(alloc);
    defer m.deinit();

    var i: i64 = 0;
    while (i < 200_000) : (i += 1) {
        try m.put(i, 1);
    }
    var s: i64 = 0;
    i = 0;
    while (i < 200_000) : (i += 1) {
        s += (m.get(i) orelse 0) + i;
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
