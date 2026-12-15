const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const n: usize = 8192;
    const d: usize = 8;
    const k: usize = 16;
    var rng: i64 = 84848484;

    var gt: [128]f64 = undefined;
    for (0..(k * d)) |c| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        gt[c] = @as(f64, @floatFromInt(@rem(rng, 1000) - 500)) / 16.0;
    }

    const pts = try alloc.alloc(f64, n * d);
    defer alloc.free(pts);
    const assign = try alloc.alloc(i32, n);
    defer alloc.free(assign);

    for (0..n) |i| {
        const g = i & 15;
        for (0..d) |dim| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            pts[i * d + dim] = gt[g * d + dim] + @as(f64, @floatFromInt(@rem(rng, 129) - 64)) / 32.0;
        }
    }

    var cent: [128]f64 = undefined;
    var sum_c: [128]f64 = undefined;
    var cnt: [16]i32 = undefined;
    @memcpy(&cent, pts[0 .. k * d]);
    var final_inertia: f64 = 0.0;

    for (0..25) |_| {
        @memset(&sum_c, 0.0);
        @memset(&cnt, 0);
        var inertia: f64 = 0.0;
        for (0..n) |i| {
            const pb = i * d;
            var best_c: usize = 0;
            var best_d: f64 = 1.0e18;
            for (0..k) |c| {
                const cb = c * d;
                var dist: f64 = 0.0;
                for (0..d) |dim| {
                    const diff = pts[pb + dim] - cent[cb + dim];
                    dist += diff * diff;
                }
                if (dist < best_d) {
                    best_d = dist;
                    best_c = c;
                }
            }
            assign[i] = @intCast(best_c);
            cnt[best_c] += 1;
            inertia += best_d;
            const cb = best_c * d;
            for (0..d) |dim| {
                sum_c[cb + dim] += pts[pb + dim];
            }
        }
        for (0..k) |c| {
            if (cnt[c] > 0) {
                const inv = 1.0 / @as(f64, @floatFromInt(cnt[c]));
                const cb = c * d;
                for (0..d) |dim| {
                    cent[cb + dim] = sum_c[cb + dim] * inv;
                }
            }
        }
        final_inertia = inertia;
    }

    var ack: i64 = 0;
    for (0..n) |i| {
        ack = @rem(ack * 31 + @as(i64, assign[i]) + 1, MOD_V);
    }

    const inertia_int: i64 = @intFromFloat(@floor(final_inertia + 0.5));
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ ack, inertia_int });
    try writer.interface.flush();
}
