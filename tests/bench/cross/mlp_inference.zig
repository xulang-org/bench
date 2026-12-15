const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const d0: usize = 64;
    const d1: usize = 128;
    const d2: usize = 64;
    const d3: usize = 16;
    var rng: i64 = 73737373;

    const w1 = try alloc.alloc(f64, d1 * d0);
    defer alloc.free(w1);
    var b1: [d1]f64 = undefined;
    const w2 = try alloc.alloc(f64, d2 * d1);
    defer alloc.free(w2);
    var b2: [d2]f64 = undefined;
    const w3 = try alloc.alloc(f64, d3 * d2);
    defer alloc.free(w3);
    var b3: [d3]f64 = undefined;

    for (0..d1 * d0) |k| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        w1[k] = @as(f64, @floatFromInt(@rem(rng, 255) - 127)) / 1024.0;
    }
    for (0..d1) |k| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        b1[k] = @as(f64, @floatFromInt(@rem(rng, 63) - 31)) / 256.0;
    }
    for (0..d2 * d1) |k| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        w2[k] = @as(f64, @floatFromInt(@rem(rng, 255) - 127)) / 1024.0;
    }
    for (0..d2) |k| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        b2[k] = @as(f64, @floatFromInt(@rem(rng, 63) - 31)) / 256.0;
    }
    for (0..d3 * d2) |k| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        w3[k] = @as(f64, @floatFromInt(@rem(rng, 255) - 127)) / 1024.0;
    }
    for (0..d3) |k| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        b3[k] = @as(f64, @floatFromInt(@rem(rng, 63) - 31)) / 256.0;
    }

    var x: [d0]f64 = undefined;
    var h1: [d1]f64 = undefined;
    var h2: [d2]f64 = undefined;
    var cls_sum: i64 = 0;
    var logit_acc: f64 = 0.0;

    for (0..2000) |_| {
        for (0..d0) |i| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            x[i] = @as(f64, @floatFromInt(@rem(rng, 255) - 127)) / 128.0;
        }
        for (0..d1) |j| {
            var s = b1[j];
            const base = j * d0;
            for (0..d0) |i| {
                s += x[i] * w1[base + i];
            }
            h1[j] = if (s > 0.0) s else 0.0;
        }
        for (0..d2) |j| {
            var s = b2[j];
            const base = j * d1;
            for (0..d1) |i| {
                s += h1[i] * w2[base + i];
            }
            h2[j] = if (s > 0.0) s else 0.0;
        }
        var best_c: usize = 0;
        var best_v: f64 = -1.0e18;
        for (0..d3) |j| {
            var s = b3[j];
            const base = j * d2;
            for (0..d2) |i| {
                s += h2[i] * w3[base + i];
            }
            if (s > best_v) {
                best_v = s;
                best_c = j;
            }
        }
        cls_sum += @intCast(best_c);
        logit_acc += @abs(best_v);
    }

    const rounded: i64 = @intFromFloat(@floor(logit_acc * 10.0 + 0.5));
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ cls_sum, rounded });
    try writer.interface.flush();
}
