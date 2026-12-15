const std = @import("std");

const SciRandom = struct {
    m: [17]i64 = @splat(0),
    idx_i: usize = 4,
    idx_j: usize = 16,

    fn init(seed: i64) SciRandom {
        const m1: i64 = 2147483647;
        const m2: i64 = 65536;
        var jseed: i64 = if (seed < 0) -seed else seed;
        if (jseed > m1) jseed = m1;
        if (@rem(jseed, 2) == 0) jseed -= 1;
        const k0 = @rem(@as(i64, 9069), m2);
        const k1 = @divTrunc(@as(i64, 9069), m2);
        var j0 = @rem(jseed, m2);
        var j1 = @divTrunc(jseed, m2);
        var r = SciRandom{};
        var iloop: usize = 0;
        while (iloop < 17) : (iloop += 1) {
            jseed = j0 * k0;
            j1 = @rem(@divTrunc(jseed, m2) + j0 * k1 + j1 * k0, @divTrunc(m2, 2));
            j0 = @rem(jseed, m2);
            r.m[iloop] = j0 + m2 * j1;
        }
        return r;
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
    var rng = SciRandom.init(113);
    var under: i64 = 0;
    var i: usize = 0;
    while (i < 5000000) : (i += 1) {
        const x = rng.nextDouble();
        const y = rng.nextDouble();
        if (x * x + y * y <= 1.0) {
            under += 1;
        }
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{under});
    try writer.interface.flush();
}
