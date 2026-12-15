const std = @import("std");

const SciRandom = struct {
    m: [17]i64 = @splat(0),
    idx_i: usize = 4,
    idx_j: usize = 16,

    fn init(seed: i64) SciRandom {
        var r = SciRandom{};
        const m1: i64 = 2147483647;
        const m2: i64 = 65536;
        var jseed: i64 = if (seed < 0) -seed else seed;
        if (jseed > m1) jseed = m1;
        if (@rem(jseed, 2) == 0) jseed -= 1;
        const k0: i64 = @rem(9069, m2);
        const k1: i64 = @divTrunc(9069, m2);
        var j0: i64 = @rem(jseed, m2);
        var j1: i64 = @divTrunc(jseed, m2);
        var iloop: usize = 0;
        while (iloop < 17) : (iloop += 1) {
            jseed = j0 * k0;
            j1 = @rem(@divTrunc(jseed, m2) + j0 * k1 + j1 * k0, @divTrunc(m2, 2));
            j0 = @rem(jseed, m2);
            r.m[iloop] = j0 + m2 * j1;
        }
        r.idx_i = 4;
        r.idx_j = 16;
        return r;
    }

    fn nextDouble(self: *SciRandom) f64 {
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
    const n: usize = 10000;
    const nz: usize = 50000;
    const nr: usize = 5;
    var rng = SciRandom.init(101010);

    const x = try init.gpa.alloc(f64, n);
    defer init.gpa.free(x);
    const y = try init.gpa.alloc(f64, n);
    defer init.gpa.free(y);
    @memset(y, 0.0);
    const val = try init.gpa.alloc(f64, nz);
    defer init.gpa.free(val);
    const col = try init.gpa.alloc(usize, nz);
    defer init.gpa.free(col);
    const row = try init.gpa.alloc(usize, n + 1);
    defer init.gpa.free(row);
    @memset(row, 0);

    for (x) |*slot| slot.* = rng.nextDouble();
    for (val) |*slot| slot.* = rng.nextDouble();

    for (0..n) |r| {
        const row_r = row[r];
        row[r + 1] = row_r + nr;
        var step = r / nr;
        if (step < 1) step = 1;
        for (0..nr) |j| {
            col[row_r + j] = (j * step) % n;
        }
    }

    var acc: f64 = 0.0;
    for (0..500) |rep| {
        for (0..n) |r| {
            var s: f64 = 0.0;
            const end = row[r + 1];
            for (row[r]..end) |ii| {
                s += x[col[ii]] * val[ii];
            }
            y[r] = s;
        }
        acc += y[rep % n];
    }

    var total = acc;
    for (y) |yi| {
        total += yi;
    }

    const ans: i64 = @intFromFloat(@floor(total * 1000.0 + 0.5));
    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{ans});
    try writer.interface.flush();
}
