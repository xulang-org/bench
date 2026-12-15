const std = @import("std");

const Vec3 = struct {
    x: f64,
    y: f64,
    z: f64,
};

pub fn main(init: std.process.Init) !void {
    var v: [256]Vec3 = undefined;
    var i: usize = 0;
    while (i < 256) : (i += 1) {
        const ii: i64 = @intCast(i);
        v[i] = .{
            .x = @floatFromInt(ii & 7),
            .y = @floatFromInt((ii * 3) & 7),
            .z = @floatFromInt((ii * 5) & 7),
        };
    }
    var acc: f64 = 0.0;
    var t: i64 = 0;
    while (t < 40_000) : (t += 1) {
        i = 0;
        while (i < 256) : (i += 1) {
            acc += v[i].x * v[i].x + v[i].y * v[i].y + v[i].z * v[i].z;
        }
    }

    const res: i64 = @intFromFloat(acc);
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{res});
    try writer.interface.flush();
}
