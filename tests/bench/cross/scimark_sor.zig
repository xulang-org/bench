const std = @import("std");

const SciRandom = struct {
    m: [17]i64,
    idx_i: usize,
    idx_j: usize,

    fn init(seed: i64) SciRandom {
        const m1: i64 = 2147483647;
        const m2: i64 = 65536;
        var jseed: i64 = if (seed < 0) -seed else seed;
        if (jseed > m1) jseed = m1;
        if (@rem(jseed, 2) == 0) jseed -= 1;
        const k0: i64 = @rem(9069, m2);
        const k1: i64 = @divTrunc(9069, m2);
        var j0: i64 = @rem(jseed, m2);
        var j1: i64 = @divTrunc(jseed, m2);
        var m: [17]i64 = undefined;
        for (0..17) |iloop| {
            jseed = j0 * k0;
            j1 = @rem(@divTrunc(jseed, m2) + j0 * k1 + j1 * k0, @divTrunc(m2, 2));
            j0 = @rem(jseed, m2);
            m[iloop] = j0 + m2 * j1;
        }
        return .{
            .m = m,
            .idx_i = 4,
            .idx_j = 16,
        };
    }

    inline fn nextDouble(self: *SciRandom) f64 {
        const m1: i64 = 2147483647;
        const dm1: f64 = 1.0 / 2147483647.0;
        var k = self.m[self.idx_i] - self.m[self.idx_j];
        if (k < 0) k += m1;
        self.m[self.idx_j] = k;
        self.idx_i = if (self.idx_i == 0) 16 else self.idx_i - 1;
        self.idx_j = if (self.idx_j == 0) 16 else self.idx_j - 1;
        return dm1 * @as(f64, @floatFromInt(k));
    }
};

pub fn main(init: std.process.Init) !void {
    const n: usize = 100;
    var rng = SciRandom.init(101010);
    const g = try init.gpa.alloc(f64, n * n);
    defer init.gpa.free(g);
    for (0..n * n) |i| {
        g[i] = rng.nextDouble();
    }

    const omega: f64 = 1.25;
    const omega_over_four: f64 = omega * 0.25;
    const one_minus_omega: f64 = 1.0 - omega;
    for (0..500) |_| {
        for (1..n - 1) |i| {
            const row = i * n;
            const up = (i - 1) * n;
            const dn = (i + 1) * n;
            for (1..n - 1) |j| {
                g[row + j] = omega_over_four * (g[up + j] + g[dn + j] + g[row + j - 1] + g[row + j + 1]) + one_minus_omega * g[row + j];
            }
        }
    }

    var total: f64 = 0.0;
    for (0..n * n) |i| {
        total += g[i];
    }
    const result: i64 = @intFromFloat(@floor(total * 1000.0 + 0.5));

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
