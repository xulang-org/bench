const std = @import("std");

fn expPoly(x_in: f64) f64 {
    const neg = x_in < 0.0;
    var x = if (neg) -x_in else x_in;
    const ln2: f64 = 0.6931471805599453;
    var k: usize = 0;
    while (x > 0.35) {
        x -= ln2;
        k += 1;
    }
    var p = 1.0 + x * (1.0 + x * (0.5 + x * ((1.0 / 6.0) + x * ((1.0 / 24.0) + x * ((1.0 / 120.0) + x * ((1.0 / 720.0) + x * ((1.0 / 5040.0) + x * (1.0 / 40320.0))))))));
    for (0..k) |_| {
        p *= 2.0;
    }
    return if (neg) 1.0 / p else p;
}

fn lnPoly(x_in: f64) f64 {
    const ln2: f64 = 0.6931471805599453;
    var x = x_in;
    var k: i32 = 0;
    while (x > 1.4142135623730951) {
        x *= 0.5;
        k += 1;
    }
    while (x < 0.7071067811865475) {
        x *= 2.0;
        k -= 1;
    }
    const u = (x - 1.0) / (x + 1.0);
    const u_sq = u * u;
    const s = 1.0 + u_sq * ((1.0 / 3.0) + u_sq * ((1.0 / 5.0) + u_sq * ((1.0 / 7.0) + u_sq * ((1.0 / 9.0) + u_sq * ((1.0 / 11.0) + u_sq * (1.0 / 13.0))))));
    return 2.0 * u * s + @as(f64, @floatFromInt(k)) * ln2;
}

fn cndf(x_in: f64) f64 {
    const inv_sqrt2pi: f64 = 0.3989422804014327;
    const ax = @abs(x_in);
    const k = 1.0 / (1.0 + 0.2316419 * ax);
    const poly = k * (0.319381530 + k * (-0.356563782 + k * (1.781477937 + k * (-1.821255978 + k * 1.330274429))));
    const pdf = inv_sqrt2pi * expPoly(-0.5 * ax * ax);
    const w = 1.0 - pdf * poly;
    return if (x_in < 0.0) (1.0 - w) else w;
}

pub fn main(init: std.process.Init) !void {
    const n_opts: usize = 250000;
    var call_sum: f64 = 0.0;
    var put_sum: f64 = 0.0;
    var rng: i64 = 987654321;

    for (0..n_opts) |_| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const s = 40.0 + @as(f64, @floatFromInt(@rem(rng, 8000))) * 0.01;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const k_strike = 40.0 + @as(f64, @floatFromInt(@rem(rng, 8000))) * 0.01;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const t_mat = 0.25 + @as(f64, @floatFromInt(@rem(rng, 400))) * 0.005;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const vol = 0.12 + @as(f64, @floatFromInt(@rem(rng, 400))) * 0.001;
        const rate: f64 = 0.05;

        const vol_sqrt_t = vol * @sqrt(t_mat);
        const d1 = (lnPoly(s / k_strike) + (rate + 0.5 * vol * vol) * t_mat) / vol_sqrt_t;
        const d2 = d1 - vol_sqrt_t;
        const disc = expPoly(-rate * t_mat);

        const n_d1 = cndf(d1);
        const n_d2 = cndf(d2);
        call_sum += s * n_d1 - k_strike * disc * n_d2;
        put_sum += k_strike * disc * (1.0 - n_d2) - s * (1.0 - n_d1);
    }

    const call_out: i64 = @intFromFloat(@floor(call_sum * 0.01 + 0.5));
    const put_out: i64 = @intFromFloat(@floor(put_sum * 0.01 + 0.5));

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ call_out, put_out });
    try writer.interface.flush();
}
