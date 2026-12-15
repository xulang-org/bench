const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const w: usize = 256;
    const h: usize = 256;
    const blocks_x: usize = 32;
    const blocks_y: usize = 32;
    const qmat = [64]i64{
        16, 11, 10, 16, 24, 40,  51,  61,  12, 12, 14, 19, 26,  58,  60,  55,
        14, 13, 16, 24, 40, 57,  69,  56,  14, 17, 22, 29, 51,  87,  80,  62,
        18, 22, 37, 56, 68, 109, 103, 77,  24, 35, 55, 64, 81,  104, 113, 92,
        49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99,
    };
    const zigzag = [64]usize{
        0,  1,  8,  16, 9,  2,  3,  10, 17, 24, 32, 25, 18, 11, 4,  5,
        12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6,  7,  14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
        58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
    };
    const dct_c = [64]i64{
        362, 362,  362,  362,  362,  362,  362,  362,
        502, 426,  284,  100,  -100, -284, -426, -502,
        473, 196,  -196, -473, -473, -196, 196,  473,
        426, -100, -502, -284, 284,  502,  100,  -426,
        362, -362, -362, 362,  362,  -362, -362, 362,
        284, -502, 100,  426,  -426, -100, 502,  -284,
        196, -473, 473,  -196, -196, 473,  -473, 196,
        100, -284, 426,  -502, 502,  -426, 284,  -100,
    };

    const img = try init.gpa.alloc(i64, w * h);
    defer init.gpa.free(img);

    var rng: i64 = 66778899;
    for (0..h) |y| {
        for (0..w) |x| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const xi: i64 = @intCast(x);
            const yi: i64 = @intCast(y);
            img[y * w + x] = (((xi * 3 + yi * 5) >> 2) + (rng & 31)) & 255;
        }
    }

    var tmp: [64]i64 = undefined;
    var coef: [64]i64 = undefined;
    var zz: [64]i64 = undefined;
    var recon: [64]i64 = undefined;
    var total_rle_tokens: i64 = 0;
    var ck: i64 = 0;

    for (0..16) |pass_u| {
        const pass: i64 = @intCast(pass_u);
        var prev_dc: i64 = 0;
        for (0..blocks_y) |by| {
            for (0..blocks_x) |bx| {
                const base_y = by * 8;
                const base_x = bx * 8;
                for (0..8) |u| {
                    const cu_off = u * 8;
                    for (0..8) |col| {
                        var sum: i64 = 0;
                        for (0..8) |r| {
                            sum += dct_c[cu_off + r] * (img[(base_y + r) * w + base_x + col] - 128 + pass);
                        }
                        tmp[u * 8 + col] = @divTrunc(sum, 1024);
                    }
                }
                for (0..8) |u| {
                    for (0..8) |v| {
                        const cv_off = v * 8;
                        var sum: i64 = 0;
                        for (0..8) |col| {
                            sum += tmp[u * 8 + col] * dct_c[cv_off + col];
                        }
                        const val = @divTrunc(sum, 1024);
                        const q = qmat[u * 8 + v];
                        coef[u * 8 + v] = if (val >= 0) @divTrunc(val + @divTrunc(q, 2), q) else -@divTrunc(-val + @divTrunc(q, 2), q);
                    }
                }
                for (0..64) |i| zz[i] = coef[zigzag[i]];
                const dc_diff = zz[0] - prev_dc;
                prev_dc = zz[0];
                var bh = dc_diff & 65535;
                total_rle_tokens += 1;
                var last_nz: usize = 63;
                while (last_nz > 0 and zz[last_nz] == 0) last_nz -= 1;
                var zeros: i64 = 0;
                if (last_nz >= 1) {
                    for (1..last_nz + 1) |i| {
                        if (zz[i] == 0) {
                            zeros += 1;
                            if (zeros == 16) {
                                total_rle_tokens += 1;
                                bh = @rem(bh * 33 + 240, mod_v);
                                zeros = 0;
                            }
                        } else {
                            total_rle_tokens += 1;
                            bh = @rem(bh * 33 + (zeros << 8) + (zz[i] & 255), mod_v);
                            zeros = 0;
                        }
                    }
                }
                if (last_nz < 63) total_rle_tokens += 1;
                for (0..64) |i| coef[i] *= qmat[i];
                for (0..8) |r| {
                    for (0..8) |v| {
                        var sum: i64 = 0;
                        for (0..8) |u| sum += dct_c[u * 8 + r] * coef[u * 8 + v];
                        tmp[r * 8 + v] = @divTrunc(sum, 1024);
                    }
                }
                for (0..8) |r| {
                    for (0..8) |c| {
                        var sum: i64 = 0;
                        for (0..8) |v| sum += tmp[r * 8 + v] * dct_c[v * 8 + c];
                        var px = @divTrunc(sum, 1024) + 128;
                        if (px < 0) {
                            px = 0;
                        } else if (px > 255) {
                            px = 255;
                        }
                        recon[r * 8 + c] = px;
                    }
                }
                ck = @rem(ck * 31 + bh + recon[0] + recon[63], mod_v);
            }
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_rle_tokens, ck });
    try writer.interface.flush();
}
