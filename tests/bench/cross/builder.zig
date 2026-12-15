const std = @import("std");

const StringBuilder = struct {
    alloc: std.mem.Allocator,
    data: []u8,
    len: usize,

    fn init(alloc: std.mem.Allocator) !StringBuilder {
        return .{
            .alloc = alloc,
            .data = try alloc.alloc(u8, 64),
            .len = 0,
        };
    }

    fn deinit(self: *StringBuilder) void {
        self.alloc.free(self.data);
    }

    fn writeByte(self: *StringBuilder, b: u8) !void {
        if (self.len + 1 >= self.data.len) {
            self.data = try self.alloc.realloc(self.data, self.data.len * 2);
        }
        self.data[self.len] = b;
        self.len += 1;
    }
};

pub fn main(init: std.process.Init) !void {
    var b = try StringBuilder.init(init.gpa);
    defer b.deinit();

    var i: i64 = 0;
    while (i < 100000) : (i += 1) {
        try b.writeByte(@intCast(48 + @rem(i, 10)));
    }

    var c: i64 = 0;
    for (b.data[0..b.len]) |byte| {
        c += byte;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ c, b.len });
    try writer.interface.flush();
}
