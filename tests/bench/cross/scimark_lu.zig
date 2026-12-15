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
    const n: usize = 100;
    var rng = SciRandom.init(101010);
    const a0 = try init.gpa.alloc(f64, n * n);
    defer init.gpa.free(a0);
    const a = try init.gpa.alloc(f64, n * n);
    defer init.gpa.free(a);
    var piv: [100]i64 = undefined;

    var i: usize = 0;
    while (i < n * n) : (i += 1) {
        a0[i] = rng.nextDouble();
    }

    var lu_acc: f64 = 0.0;
    var piv_chk: i64 = 0;
    var rep: usize = 0;
    while (rep < 30) : (rep += 1) {
        @memcpy(a, a0);
        var j: usize = 0;
        while (j < n) : (j += 1) {
            var jp = j;
            var t = @abs(a[j * n + j]);
            var row: usize = j + 1;
            while (row < n) : (row += 1) {
                const ab = @abs(a[row * n + j]);
                if (ab > t) {
                    jp = row;
                    t = ab;
                }
            }
            piv[j] = @intCast(jp);
            if (jp != j) {
                var k: usize = 0;
                while (k < n) : (k += 1) {
                    const tmp = a[j * n + k];
                    a[j * n + k] = a[jp * n + k];
                    a[jp * n + k] = tmp;
                }
            }
            if (j < n - 1) {
                const recp = 1.0 / a[j * n + j];
                var k: usize = j + 1;
                while (k < n) : (k += 1) {
                    a[k * n + j] *= recp;
                }
                var ii: usize = j + 1;
                while (ii < n) : (ii += 1) {
                    const aii = a[ii * n + j];
                    var jj: usize = j + 1;
                    while (jj < n) : (jj += 1) {
                        a[ii * n + jj] -= aii * a[j * n + jj];
                    }
                }
            }
        }
        i = 0;
        while (i < n * n) : (i += 1) {
            lu_acc += @abs(a[i]);
        }
        var ps: i64 = 0;
        i = 0;
        while (i < n) : (i += 1) {
            ps += piv[i];
        }
        piv_chk = @rem(piv_chk + ps, 1000000007);
    }
    const ans: i64 = @as(i64, @intFromFloat(@floor(lu_acc * 100.0 + 0.5))) + piv_chk;

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{ans});
    try writer.interface.flush();
}
