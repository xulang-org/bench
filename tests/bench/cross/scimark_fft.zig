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

fn fftBitreverse(data: []f64, n: usize) void {
    var j: usize = 0;
    var i: usize = 0;
    while (i < n - 1) : (i += 1) {
        if (i < j) {
            const ii = 2 * i;
            const jj = 2 * j;
            const tr = data[ii];
            const ti = data[ii + 1];
            data[ii] = data[jj];
            data[ii + 1] = data[jj + 1];
            data[jj] = tr;
            data[jj + 1] = ti;
        }
        var k = n >> 1;
        while (k <= j) {
            j -= k;
            k >>= 1;
        }
        j += k;
    }
}

fn fftTransform(data: []f64, n: usize, direction: f64) void {
    const pi: f64 = 3.14159265358979323846;
    fftBitreverse(data, n);
    var dual: usize = 1;
    var bit: usize = 0;
    while (bit < 10) : (bit += 1) {
        var w_real: f64 = 1.0;
        var w_imag: f64 = 0.0;
        const theta = 2.0 * direction * pi / (2.0 * @as(f64, @floatFromInt(dual)));
        const s = @sin(theta);
        const t = @sin(theta * 0.5);
        const s2 = 2.0 * t * t;

        var b: usize = 0;
        while (b < n) : (b += 2 * dual) {
            const i = 2 * b;
            const j = 2 * (b + dual);
            const wd_real = data[j];
            const wd_imag = data[j + 1];
            data[j] = data[i] - wd_real;
            data[j + 1] = data[i + 1] - wd_imag;
            data[i] += wd_real;
            data[i + 1] += wd_imag;
        }

        var a: usize = 1;
        while (a < dual) : (a += 1) {
            const tmp_real = w_real - s * w_imag - s2 * w_real;
            const tmp_imag = w_imag + s * w_real - s2 * w_imag;
            w_real = tmp_real;
            w_imag = tmp_imag;
            b = 0;
            while (b < n) : (b += 2 * dual) {
                const i = 2 * (b + a);
                const j = 2 * (b + a + dual);
                const z1_real = data[j];
                const z1_imag = data[j + 1];
                const wd_real = w_real * z1_real - w_imag * z1_imag;
                const wd_imag = w_real * z1_imag + w_imag * z1_real;
                data[j] = data[i] - wd_real;
                data[j + 1] = data[i + 1] - wd_imag;
                data[i] += wd_real;
                data[i + 1] += wd_imag;
            }
        }
        dual *= 2;
    }
}

pub fn main(init: std.process.Init) !void {
    const n: usize = 1024;
    var rng = SciRandom.init(101010);
    var orig: [2048]f64 = undefined;
    var data: [2048]f64 = undefined;
    for (&orig) |*slot| slot.* = rng.nextDouble();

    const norm: f64 = 1.0 / @as(f64, @floatFromInt(n));
    var acc: f64 = 0.0;
    var rep: usize = 0;
    while (rep < 200) : (rep += 1) {
        @memcpy(&data, &orig);
        fftTransform(&data, n, -1.0);
        acc += @abs(data[0]) + @abs(data[1]) + @abs(data[2 * ((rep * 7) % 512)]);
        fftTransform(&data, n, 1.0);
        for (&data) |*slot| slot.* *= norm;
        acc += @abs(data[2 * ((rep * 13) % 512)]);
    }

    const ans: i64 = @intFromFloat(@floor(acc * 10.0 + 0.5));
    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{ans});
    try writer.interface.flush();
}
