const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const nx: usize = 64;
    const ny: usize = 64;
    const nc: usize = 64 * 64;
    const steps: usize = 140;
    const omega: f64 = 1.0 / 0.8;
    const u_lid: f64 = 0.08;
    const cx = [9]isize{ 0, 1, 0, -1, 0, 1, -1, -1, 1 };
    const cy = [9]isize{ 0, 0, 1, 0, -1, 1, 1, -1, -1 };
    const cx_f = [9]f64{ 0, 1, 0, -1, 0, 1, -1, -1, 1 };
    const cy_f = [9]f64{ 0, 0, 1, 0, -1, 1, 1, -1, -1 };
    const opp = [9]usize{ 0, 3, 4, 1, 2, 7, 8, 5, 6 };
    const wt = [9]f64{
        4.0 / 9.0, 1.0 / 9.0,  1.0 / 9.0,  1.0 / 9.0,  1.0 / 9.0,
        1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0,
    };

    const solid = try alloc.alloc(u8, nc);
    defer alloc.free(solid);
    @memset(solid, 0);

    const f = try alloc.alloc(f64, nc * 9);
    defer alloc.free(f);

    const f_next = try alloc.alloc(f64, nc * 9);
    defer alloc.free(f_next);

    const ux_arr = try alloc.alloc(f64, nc);
    defer alloc.free(ux_arr);
    @memset(ux_arr, 0.0);

    const uy_arr = try alloc.alloc(f64, nc);
    defer alloc.free(uy_arr);
    @memset(uy_arr, 0.0);

    for (0..ny) |y| {
        for (0..nx) |x| {
            const idx = y * nx + x;
            const dx: isize = @as(isize, @intCast(x)) - 24;
            const dy: isize = @as(isize, @intCast(y)) - 28;
            if (x == 0 or x == nx - 1 or y == 0 or y == ny - 1 or (dx * dx + dy * dy <= 36)) {
                solid[idx] = 1;
            }
            for (0..9) |d| {
                f[idx * 9 + d] = wt[d];
                f_next[idx * 9 + d] = wt[d];
            }
        }
    }

    for (0..steps) |_| {
        var idx: usize = 0;
        for (0..ny) |yi| {
            for (0..nx) |xi| {
                if (solid[idx] == 0) {
                    var rho: f64 = 0.0;
                    var ux: f64 = 0.0;
                    var uy: f64 = 0.0;
                    const base = idx * 9;
                    for (0..9) |d| {
                        const fv = f[base + d];
                        rho += fv;
                        ux += fv * cx_f[d];
                        uy += fv * cy_f[d];
                    }
                    const inv_rho = 1.0 / rho;
                    ux *= inv_rho;
                    uy *= inv_rho;
                    ux_arr[idx] = ux;
                    uy_arr[idx] = uy;
                    const u_sq = ux * ux + uy * uy;
                    for (0..9) |d| {
                        const cu = ux * cx_f[d] + uy * cy_f[d];
                        const feq = wt[d] * rho * (1.0 + 3.0 * cu + 4.5 * cu * cu - 1.5 * u_sq);
                        const fout = f[base + d] * (1.0 - omega) + feq * omega;
                        const nyi: isize = @as(isize, @intCast(yi)) + cy[d];
                        const nxi: isize = @as(isize, @intCast(xi)) + cx[d];
                        const n_idx: usize = @intCast(nyi * @as(isize, @intCast(nx)) + nxi);
                        if (solid[n_idx] != 0) {
                            f_next[base + opp[d]] = fout;
                        } else {
                            f_next[n_idx * 9 + d] = fout;
                        }
                    }
                }
                idx += 1;
            }
        }
        const y_top = ny - 2;
        for (1..nx - 1) |xi| {
            const c_idx = y_top * nx + xi;
            if (solid[c_idx] == 0) {
                const base = c_idx * 9;
                f_next[base + 7] -= 6.0 * (1.0 / 36.0) * u_lid;
                f_next[base + 8] += 6.0 * (1.0 / 36.0) * u_lid;
            }
        }
        @memcpy(f, f_next);
    }

    var ke_sum: f64 = 0.0;
    var mom_sum: f64 = 0.0;
    for (1..ny - 1) |yi| {
        for (1..nx - 1) |xi| {
            const idx = yi * nx + xi;
            if (solid[idx] == 0) {
                const ux = ux_arr[idx];
                const uy = uy_arr[idx];
                ke_sum += ux * ux + uy * uy;
                mom_sum += ux + @abs(uy);
            }
        }
    }

    const ke_out: i64 = @intFromFloat(@floor(ke_sum * 1000000.0 + 0.5));
    const mom_out: i64 = @intFromFloat(@floor(mom_sum * 100000.0 + 0.5));
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ ke_out, mom_out });
    try writer.interface.flush();
}
