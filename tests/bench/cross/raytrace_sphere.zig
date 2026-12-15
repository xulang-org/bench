const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var cx: [16]f64 = undefined;
    var cy: [16]f64 = undefined;
    var cz: [16]f64 = undefined;
    var cr: [16]f64 = undefined;
    var sr: [16]f64 = undefined;
    var sg: [16]f64 = undefined;
    var sb: [16]f64 = undefined;
    var refl: [16]f64 = undefined;

    cx[0] = 0.0;
    cy[0] = -1001.5;
    cz[0] = -6.0;
    cr[0] = 1000.0;
    sr[0] = 0.45;
    sg[0] = 0.48;
    sb[0] = 0.52;
    refl[0] = 0.25;

    var rng: i64 = 44556677;
    var i: usize = 1;
    while (i < 16) : (i += 1) {
        const row: usize = (i - 1) / 5;
        const col: usize = (i - 1) % 5;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        cx[i] = -3.2 + @as(f64, @floatFromInt(col)) * 1.6 + @as(f64, @floatFromInt(@rem(rng, 41) - 20)) / 128.0;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        cy[i] = -0.7 + @as(f64, @floatFromInt(row)) * 1.1 + @as(f64, @floatFromInt(@rem(rng, 33) - 16)) / 128.0;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        cz[i] = -4.2 - @as(f64, @floatFromInt(row)) * 1.8 - @as(f64, @floatFromInt(@rem(rng, 33))) / 64.0;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        cr[i] = 0.45 + @as(f64, @floatFromInt(@rem(rng, 17))) / 64.0;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        sr[i] = 0.25 + @as(f64, @floatFromInt(@rem(rng, 48))) / 64.0;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        sg[i] = 0.25 + @as(f64, @floatFromInt(@rem(rng, 48))) / 64.0;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        sb[i] = 0.25 + @as(f64, @floatFromInt(@rem(rng, 48))) / 64.0;
        refl[i] = 0.2 + @as(f64, @floatFromInt(i % 4)) * 0.15;
    }

    const lx: f64 = 0.5773502691896258;
    const ly: f64 = 0.5773502691896258;
    const lz: f64 = 0.5773502691896258;
    const w: usize = 320;
    const h: usize = 240;
    var hit_count: i64 = 0;
    var total_lum: f64 = 0.0;

    for (0..h) |py| {
        const v = (0.5 - (@as(f64, @floatFromInt(py)) + 0.5) / 240.0) * 1.5;
        for (0..w) |px| {
            const u = ((@as(f64, @floatFromInt(px)) + 0.5) / 320.0 - 0.5) * 2.0;
            const inv_l = 1.0 / @sqrt(u * u + v * v + 1.0);
            var ox: f64 = 0.0;
            var oy: f64 = 0.2;
            var oz: f64 = 0.0;
            var dx: f64 = u * inv_l;
            var dy: f64 = v * inv_l;
            var dz: f64 = -1.0 * inv_l;
            var att: f64 = 1.0;
            var pr: f64 = 0.0;
            var pg: f64 = 0.0;
            var pb: f64 = 0.0;

            for (0..3) |_| {
                var best_t: f64 = 1.0e18;
                var best_i: isize = -1;
                for (0..16) |idx| {
                    const ocx = ox - cx[idx];
                    const ocy = oy - cy[idx];
                    const ocz = oz - cz[idx];
                    const b = ocx * dx + ocy * dy + ocz * dz;
                    const c = ocx * ocx + ocy * ocy + ocz * ocz - cr[idx] * cr[idx];
                    const disc = b * b - c;
                    if (disc > 0.0) {
                        const t = -b - @sqrt(disc);
                        if (t > 0.0005 and t < best_t) {
                            best_t = t;
                            best_i = @intCast(idx);
                        }
                    }
                }
                if (best_i == -1) {
                    const sky = 0.5 * (dy + 1.0);
                    pr += att * (0.2 + 0.4 * sky);
                    pg += att * (0.3 + 0.4 * sky);
                    pb += att * (0.5 + 0.4 * sky);
                    break;
                }
                hit_count += 1;
                const bi: usize = @intCast(best_i);
                const hx = ox + dx * best_t;
                const hy = oy + dy * best_t;
                const hz = oz + dz * best_t;
                const inv_r = 1.0 / cr[bi];
                const nx = (hx - cx[bi]) * inv_r;
                const ny = (hy - cy[bi]) * inv_r;
                const nz = (hz - cz[bi]) * inv_r;

                const sox = hx + nx * 0.002;
                const soy = hy + ny * 0.002;
                const soz = hz + nz * 0.002;
                var in_shadow = false;
                for (0..16) |j| {
                    const ocx = sox - cx[j];
                    const ocy = soy - cy[j];
                    const ocz = soz - cz[j];
                    const b = ocx * lx + ocy * ly + ocz * lz;
                    const c = ocx * ocx + ocy * ocy + ocz * ocz - cr[j] * cr[j];
                    const disc = b * b - c;
                    if (disc > 0.0) {
                        const st = -b - @sqrt(disc);
                        if (st > 0.0005) {
                            in_shadow = true;
                            break;
                        }
                    }
                }

                var diff: f64 = 0.0;
                var spec: f64 = 0.0;
                if (!in_shadow) {
                    const ndotl = nx * lx + ny * ly + nz * lz;
                    if (ndotl > 0.0) {
                        diff = ndotl;
                        const hx2 = lx - dx;
                        const hy2 = ly - dy;
                        const hz2 = lz - dz;
                        const hinv = 1.0 / @sqrt(hx2 * hx2 + hy2 * hy2 + hz2 * hz2);
                        const ndoth = (nx * hx2 + ny * hy2 + nz * hz2) * hinv;
                        if (ndoth > 0.0) {
                            const s2 = ndoth * ndoth;
                            const s4 = s2 * s2;
                            spec = s4 * s4 * 0.5;
                        }
                    }
                }
                const shade = 0.1 + 0.75 * diff;
                const kr = refl[bi];
                pr += att * (1.0 - kr) * (sr[bi] * shade + spec);
                pg += att * (1.0 - kr) * (sg[bi] * shade + spec);
                pb += att * (1.0 - kr) * (sb[bi] * shade + spec);
                att *= kr;
                if (att < 0.02) break;
                const dot2 = 2.0 * (dx * nx + dy * ny + dz * nz);
                dx -= dot2 * nx;
                dy -= dot2 * ny;
                dz -= dot2 * nz;
                ox = sox;
                oy = soy;
                oz = soz;
            }
            total_lum += pr + pg + pb;
        }
    }

    const lum_i: i64 = @intFromFloat(@floor(total_lum * 10.0 + 0.5));
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ hit_count, lum_i });
    try writer.interface.flush();
}
