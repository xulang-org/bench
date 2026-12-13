const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const nx: usize = 128;
    const ny: usize = 128;
    const nn: usize = nx * ny;
    const tmax: i64 = 180;
    const inv_nn: f64 = 1.0 / @as(f64, @floatFromInt(nn));

    const ex = try alloc.alloc(f64, nn);
    defer alloc.free(ex);
    const ey = try alloc.alloc(f64, nn);
    defer alloc.free(ey);
    const hz = try alloc.alloc(f64, nn);
    defer alloc.free(hz);

    var i: usize = 0;
    while (i < nx) : (i += 1) {
        var j: usize = 0;
        while (j < ny) : (j += 1) {
            const idx = i * ny + j;
            ex[idx] = @as(f64, @floatFromInt(i * (j + 1))) * inv_nn;
            ey[idx] = @as(f64, @floatFromInt(i * (j + 2))) * inv_nn;
            hz[idx] = @as(f64, @floatFromInt(i * (j + 3))) * inv_nn;
        }
    }

    var t: i64 = 0;
    while (t < tmax) : (t += 1) {
        const ft: f64 = @as(f64, @floatFromInt(t)) * 0.01;
        var j: usize = 0;
        while (j < ny) : (j += 1) {
            ey[j] = ft;
        }
        i = 1;
        while (i < nx) : (i += 1) {
            const base = i * ny;
            const prev = base - ny;
            j = 0;
            while (j < ny) : (j += 1) {
                ey[base + j] -= 0.5 * (hz[base + j] - hz[prev + j]);
            }
        }
        i = 0;
        while (i < nx) : (i += 1) {
            const base = i * ny;
            j = 1;
            while (j < ny) : (j += 1) {
                ex[base + j] -= 0.5 * (hz[base + j] - hz[base + j - 1]);
            }
        }
        i = 0;
        while (i < nx - 1) : (i += 1) {
            const base = i * ny;
            const nxt = base + ny;
            j = 0;
            while (j < ny - 1) : (j += 1) {
                hz[base + j] -= 0.7 * (ex[base + j + 1] - ex[base + j] + ey[nxt + j] - ey[base + j]);
            }
        }
    }

    var e_energy: f64 = 0.0;
    var hz_abs: f64 = 0.0;
    var k: usize = 0;
    while (k < nn) : (k += 1) {
        e_energy += ex[k] * ex[k] + ey[k] * ey[k];
        hz_abs += @abs(hz[k]);
    }

    var out_buf: [256]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &out_buf);
    const q1: i64 = @intFromFloat(@floor(e_energy * 100.0 + 0.5));
    const q2: i64 = @intFromFloat(@floor(hz_abs * 100.0 + 0.5));
    try w.interface.print("{d}\n{d}\n", .{ q1, q2 });
    try w.interface.flush();
}
