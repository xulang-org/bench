const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const total_len: usize = 100000;
    const s = try init.gpa.alloc(u8, total_len);
    defer init.gpa.free(s);

    const pat = "0123456789";
    var i: usize = 0;
    while (i < 10000) : (i += 1) {
        @memcpy(s[i * 10 ..][0..10], pat);
    }

    var hits: i64 = 0;
    var k: i64 = 0;
    while (k < 20) : (k += 1) {
        if (std.mem.findScalar(u8, s, '9') != null) {
            hits += 1;
        }
        if (std.mem.find(u8, s, "89012") != null) {
            hits += 1;
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ hits, total_len });
    try writer.interface.flush();
}
