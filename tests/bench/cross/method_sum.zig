const std = @import("std");

const Acc = struct {
    n: i64 = 0,

    fn add(self: *Acc, x: i64) void {
        self.n += x;
    }
};

pub fn main(init: std.process.Init) !void {
    var it = try std.process.Args.Iterator.initAllocator(init.minimal.args, init.gpa);
    defer it.deinit();
    var argc: usize = 0;
    while (it.skip()) argc += 1;

    var limit: i64 = 8000000;
    if (argc > 1000) {
        limit -= @as(i64, @intCast(argc));
    }

    var a = Acc{};
    var i: i64 = 0;
    while (i < limit) : (i += 1) {
        a.add(i & 7);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{a.n});
    try writer.interface.flush();
}
