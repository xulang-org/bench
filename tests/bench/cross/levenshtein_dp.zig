const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var a: [256]i64 = undefined;
    var b: [256]i64 = undefined;
    var dp: [512]i64 = undefined;

    var rng: i64 = 987654321;
    var sum_lev: i64 = 0;
    var ck_lev: i64 = 0;
    for (0..400) |_| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const la: usize = @intCast(120 + @rem(rng, 100));
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const lb: usize = @intCast(120 + @rem(rng, 100));
        for (0..la) |i| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            a[i] = 97 + ((rng >> 16) & 7);
        }
        for (0..lb) |i| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            if (i < la and @rem(rng, 5) == 0) {
                b[i] = a[i];
            } else {
                b[i] = 97 + ((rng >> 16) & 7);
            }
        }

        for (0..lb + 1) |j| {
            dp[j] = @intCast(j);
        }
        for (1..la + 1) |i| {
            const cur_off = (i & 1) * 256;
            const prev_off = 256 - cur_off;
            dp[cur_off] = @intCast(i);
            const ai = a[i - 1];
            for (1..lb + 1) |j| {
                const cost: i64 = if (ai == b[j - 1]) 0 else 1;
                const d1 = dp[prev_off + j] + 1;
                const d2 = dp[cur_off + j - 1] + 1;
                const d3 = dp[prev_off + j - 1] + cost;
                var best = d1;
                if (d2 < best) best = d2;
                if (d3 < best) best = d3;
                dp[cur_off + j] = best;
            }
        }
        const d = dp[(la & 1) * 256 + lb];
        sum_lev += d;
        ck_lev = @rem(ck_lev * 1_000_003 + d, 1_000_000_007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ sum_lev, ck_lev });
    try writer.interface.flush();
}
