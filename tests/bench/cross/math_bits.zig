const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var x: u64 = 0x123456789abcdef0;
    var sum: u64 = 0;
    var i: u64 = 0;
    while (i < 5000000) : (i += 1) {
        x = std.math.rotl(u64, x ^ i, 13);
        const lz: u64 = @clz(x);
        sum +%= 64 - lz;
        sum +%= lz;
        sum +%= @ctz(x);
        sum +%= @popCount(x);
        x = @byteSwap(x);
        sum ^= @bitReverse(x);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{@as(i64, @bitCast(sum))});
    try writer.interface.flush();
}
