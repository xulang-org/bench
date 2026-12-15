const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const n: usize = 100000;
    const data = try init.gpa.alloc(i64, n);
    defer init.gpa.free(data);

    var seed: i64 = 123456789;
    for (0..n) |i| {
        seed = (seed * 1103515245 + 12345) & 2147483647;
        data[i] = seed & 255;
    }

    const poly: i64 = 3988292384;
    const mask32: i64 = 4294967295;
    var total: i64 = 0;
    var round: i64 = 0;
    while (round < 20) : (round += 1) {
        var crc = mask32;
        for (0..n) |k| {
            const b = data[k];
            crc = crc ^ b;
            var bit: usize = 0;
            while (bit < 8) : (bit += 1) {
                if ((crc & 1) != 0) {
                    crc = ((crc >> 1) & 2147483647) ^ poly;
                } else {
                    crc = (crc >> 1) & 2147483647;
                }
            }
        }
        total += crc ^ mask32;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
