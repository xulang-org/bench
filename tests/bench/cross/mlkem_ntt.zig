const std = @import("std");

fn bitrev7(x: usize) usize {
    var r: usize = 0;
    for (0..7) |i| {
        r = (r << 1) | ((x >> @intCast(i)) & 1);
    }
    return r;
}

inline fn modQ(a: i32) i32 {
    const r = @rem(a, 3329);
    return if (r < 0) r + 3329 else r;
}

fn nttFwd(a: []i32, zetas: []const i32) void {
    var k: usize = 1;
    var len: usize = 128;
    while (len >= 2) : (len >>= 1) {
        var start: usize = 0;
        while (start < 256) : (start += len * 2) {
            const z = zetas[k];
            k += 1;
            var j = start;
            while (j < start + len) : (j += 1) {
                const t = @rem(z * a[j + len], 3329);
                const u = a[j];
                var hi = u + t;
                if (hi >= 3329) hi -= 3329;
                var lo = u - t;
                if (lo < 0) lo += 3329;
                a[j] = hi;
                a[j + len] = lo;
            }
        }
    }
}

fn nttInv(a: []i32, zetas: []const i32) void {
    var k: usize = 127;
    var len: usize = 2;
    while (len <= 128) : (len <<= 1) {
        var start: usize = 0;
        while (start < 256) : (start += len * 2) {
            const z = zetas[k];
            k -%= 1;
            var j = start;
            while (j < start + len) : (j += 1) {
                const t = a[j];
                var sum = t + a[j + len];
                if (sum >= 3329) sum -= 3329;
                var diff = a[j + len] - t;
                if (diff < 0) diff += 3329;
                a[j] = sum;
                a[j + len] = @rem(z * diff, 3329);
            }
        }
    }
    for (0..256) |j| {
        a[j] = @rem(a[j] * 3303, 3329);
    }
}

fn basemulAcc(r: []i32, a: []const i32, b: []const i32, zetas: []const i32) void {
    for (0..64) |i| {
        const z = zetas[64 + i];
        const idx0 = i * 4;
        const a0 = a[idx0];
        const a1 = a[idx0 + 1];
        const b0 = b[idx0];
        const b1 = b[idx0 + 1];
        r[idx0] = @rem(r[idx0] + @rem(a0 * b0 + @rem(a1 * b1, 3329) * z, 3329), 3329);
        r[idx0 + 1] = @rem(r[idx0 + 1] + @rem(a0 * b1 + a1 * b0, 3329), 3329);
        const idx1 = idx0 + 2;
        const a2 = a[idx1];
        const a3 = a[idx1 + 1];
        const b2 = b[idx1];
        const b3 = b[idx1 + 1];
        r[idx1] = @rem(r[idx1] + @rem(a2 * b2 + @rem(a3 * b3, 3329) * (3329 - z), 3329), 3329);
        r[idx1 + 1] = @rem(r[idx1 + 1] + @rem(a2 * b3 + a3 * b2, 3329), 3329);
    }
}

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const q: i32 = 3329;
    const k_dim: usize = 3;
    const rounds: usize = 800;

    var pow_z: [128]i32 = undefined;
    var zetas: [128]i32 = undefined;
    var cur: i32 = 1;
    for (0..128) |i| {
        pow_z[i] = cur;
        cur = @rem(cur * 17, q);
    }
    for (0..128) |i| {
        zetas[i] = pow_z[bitrev7(i)];
    }

    var mat_a: [3 * 3 * 256]i32 = undefined;
    var vec_s: [3 * 256]i32 = undefined;
    var vec_e: [3 * 256]i32 = undefined;
    var vec_t: [3 * 256]i32 = undefined;

    var rng: i64 = 654321987;
    for (0..(k_dim * k_dim * 256)) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        mat_a[i] = @intCast(@rem(rng >> 8, q));
    }

    var coeff_sum: i64 = 0;
    var ck: i64 = 0;
    for (0..rounds) |rd| {
        for (0..(k_dim * 256)) |i| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            vec_s[i] = modQ(@intCast(((rng >> 8) & 3) - ((rng >> 10) & 3)));
            rng = (rng * 1103515245 + 12345) & 2147483647;
            vec_e[i] = modQ(@intCast(((rng >> 8) & 3) - ((rng >> 10) & 3)));
            vec_t[i] = 0;
        }
        for (0..k_dim) |r| {
            nttFwd(vec_s[r * 256 .. (r + 1) * 256], &zetas);
        }
        for (0..k_dim) |r| {
            for (0..k_dim) |c| {
                const a_off = (r * k_dim + c) * 256;
                basemulAcc(
                    vec_t[r * 256 .. (r + 1) * 256],
                    mat_a[a_off .. a_off + 256],
                    vec_s[c * 256 .. (c + 1) * 256],
                    &zetas,
                );
            }
            nttInv(vec_t[r * 256 .. (r + 1) * 256], &zetas);
            for (0..256) |i| {
                vec_t[r * 256 + i] = @rem(vec_t[r * 256 + i] + vec_e[r * 256 + i], q);
            }
        }
        var h: i64 = 0;
        for (0..(k_dim * 256)) |i| {
            coeff_sum += vec_t[i];
            if ((i & 15) == 0) {
                h = @rem(h * 131 + vec_t[i], mod_v);
            }
        }
        mat_a[(rd * 17) % (k_dim * k_dim * 256)] = @rem(vec_t[0] + vec_t[255], q);
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ coeff_sum, ck });
    try writer.interface.flush();
}
