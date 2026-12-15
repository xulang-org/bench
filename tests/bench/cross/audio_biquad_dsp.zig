const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const n_frames: usize = 384;
    const frame_len: usize = 1024;
    const n_biquads: usize = 4;

    const b0 = [4]f64{ 0.0674552738890719, 0.2928932188134525, 0.1453240415591731, 0.4208077785354328 };
    const b1 = [4]f64{ 0.1349105477781438, 0.0, -0.2906480831183462, 0.8416155570708656 };
    const b2 = [4]f64{ 0.0674552738890719, -0.2928932188134525, 0.1453240415591731, 0.4208077785354328 };
    const a1 = [4]f64{ -1.1429805025399011, -0.585786437626905, -0.7834512345678901, 0.3695273773512415 };
    const a2 = [4]f64{ 0.4128015980961886, 0.1715728752538099, 0.3210987654321099, 0.1958157126558319 };
    const fir = [16]f64{ 0.012, 0.025, 0.044, 0.068, 0.092, 0.114, 0.130, 0.140, 0.140, 0.130, 0.114, 0.092, 0.068, 0.044, 0.025, 0.012 };

    var z1: [8]f64 = @splat(0.0);
    var z2: [8]f64 = @splat(0.0);
    var hist_l: [16]f64 = @splat(0.0);
    var hist_r: [16]f64 = @splat(0.0);
    var hpos: usize = 0;
    var buf_l: [1024]f64 = undefined;
    var buf_r: [1024]f64 = undefined;
    var rng: i64 = 987654321;
    var peak_crossings: i64 = 0;
    var rms_sum: f64 = 0.0;

    for (0..n_frames) |fr| {
        for (0..frame_len) |s| {
            const t1: i64 = @as(i64, @intCast((s * 7 + fr * 13) & 63)) - 32;
            const t2: i64 = @as(i64, @intCast((s * 19 + fr * 5) & 127)) - 64;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const noise: f64 = @as(f64, @floatFromInt((rng & 255) - 128)) / 2048.0;
            const t1f: f64 = @floatFromInt(t1);
            const t2f: f64 = @floatFromInt(t2);
            buf_l[s] = t1f / 32.0 + t2f / 128.0 + noise;
            buf_r[s] = t2f / 64.0 - t1f / 48.0 - noise;
        }
        var sq_sum: f64 = 0.0;
        var prev_l: f64 = 0.0;
        for (0..frame_len) |s| {
            var xl = buf_l[s];
            var xr = buf_r[s];
            for (0..n_biquads) |st| {
                const yl = b0[st] * xl + z1[st];
                z1[st] = b1[st] * xl - a1[st] * yl + z2[st];
                z2[st] = b2[st] * xl - a2[st] * yl;
                xl = yl;
                const r_idx = 4 + st;
                const yr = b0[st] * xr + z1[r_idx];
                z1[r_idx] = b1[st] * xr - a1[st] * yr + z2[r_idx];
                z2[r_idx] = b2[st] * xr - a2[st] * yr;
                xr = yr;
            }
            hist_l[hpos] = xl;
            hist_r[hpos] = xr;
            if ((s & 1) == 1) {
                var fl: f64 = 0.0;
                var fr_s: f64 = 0.0;
                for (0..16) |k| {
                    const idx = (hpos -% k) & 15;
                    const c = fir[k];
                    fl += c * hist_l[idx];
                    fr_s += c * hist_r[idx];
                }
                if ((prev_l <= 0.0005 and fl > 0.0005) or (prev_l >= -0.0005 and fl < -0.0005)) {
                    peak_crossings += 1;
                }
                prev_l = fl;
                sq_sum += fl * fl + fr_s * fr_s;
            }
            hpos = (hpos + 1) & 15;
        }
        rms_sum += @sqrt(sq_sum / @as(f64, @floatFromInt(frame_len)));
    }

    const rms_int: i64 = @intFromFloat(@floor(rms_sum * 10000.0 + 0.5));
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ peak_crossings, rms_int });
    try writer.interface.flush();
}
