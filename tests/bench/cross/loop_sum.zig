const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var it = try std.process.Args.Iterator.initAllocator(init.minimal.args, init.gpa);
    defer it.deinit();
    var argc: usize = 0;
    while (it.skip()) argc += 1;
    var limit: i64 = 50_000_000;
    if (argc > 1000) {
        limit -= @as(i64, @intCast(argc));
    }

    var s: i64 = 0;
    var i: i64 = 0;
    while (i < limit) : (i += 1) {
        s += i & 1023;
    }
    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
