const std = @import("std");

var gf_exp: [512]i32 = @splat(0);
var gf_log: [256]i32 = @splat(0);

inline fn gfMul(a: i32, b: i32) i32 {
    if (a == 0 or b == 0) return 0;
    return gf_exp[@intCast(gf_log[@intCast(a)] + gf_log[@intCast(b)])];
}

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const k: usize = 10;
    const n: usize = 14;
    const shard_sz: usize = 2048;
    const n_stripes: usize = 64;

    var x: i32 = 1;
    var i: usize = 0;
    while (i < 255) : (i += 1) {
        gf_exp[i] = x;
        gf_exp[i + 255] = x;
        gf_log[@intCast(x)] = @intCast(i);
        x <<= 1;
        if (x >= 256) x ^= 285;
    }

    var enc_mat: [14 * 10]i32 = @splat(0);
    for (0..k) |r| {
        enc_mat[r * k + r] = 1;
    }
    for (0..4) |r| {
        for (0..k) |c| {
            enc_mat[(k + r) * k + c] = gf_exp[@intCast(255 - gf_log[r ^ (4 + c)])];
        }
    }

    const alloc = init.gpa;
    const data = try alloc.alloc(u8, k * shard_sz);
    defer alloc.free(data);
    const shards = try alloc.alloc(u8, n * shard_sz);
    defer alloc.free(shards);
    const rec = try alloc.alloc(u8, k * shard_sz);
    defer alloc.free(rec);

    var sub_mat: [100]i32 = undefined;
    var inv_mat: [100]i32 = undefined;
    var surv: [10]usize = undefined;
    var rng: i64 = 246813579;
    var reconstructed_bytes: i64 = 0;
    var ck: i64 = 0;

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);

    for (0..n_stripes) |stripe| {
        for (0..k * shard_sz) |idx| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const v: u8 = @truncate(@as(u64, @intCast(rng >> 8)) & 255);
            data[idx] = v;
            shards[idx] = v;
        }
        for (0..4) |p| {
            const dst = shards[(k + p) * shard_sz ..][0..shard_sz];
            @memset(dst, 0);
            for (0..k) |c| {
                const coef = enc_mat[(k + p) * k + c];
                if (coef != 0) {
                    const lc = gf_log[@intCast(coef)];
                    const src = data[c * shard_sz ..][0..shard_sz];
                    for (0..shard_sz) |idx| {
                        const d = src[idx];
                        if (d != 0) {
                            dst[idx] ^= @truncate(@as(u32, @intCast(gf_exp[@intCast(lc + gf_log[d])])));
                        }
                    }
                }
            }
        }

        const drop_start = (stripe * 3) % n;
        var is_drop: [14]bool = @splat(false);
        for (0..4) |d| {
            is_drop[(drop_start + d) % n] = true;
        }
        var si: usize = 0;
        for (0..n) |idx| {
            if (!is_drop[idx]) {
                surv[si] = idx;
                si += 1;
            }
        }

        for (0..k) |r| {
            const sr = surv[r];
            for (0..k) |c| {
                sub_mat[r * k + c] = enc_mat[sr * k + c];
                inv_mat[r * k + c] = if (r == c) 1 else 0;
            }
        }

        for (0..k) |col| {
            var piv = col;
            while (piv < k and sub_mat[piv * k + col] == 0) : (piv += 1) {}
            if (piv != col) {
                for (0..k) |c| {
                    const t1 = sub_mat[col * k + c];
                    sub_mat[col * k + c] = sub_mat[piv * k + c];
                    sub_mat[piv * k + c] = t1;
                    const t2 = inv_mat[col * k + c];
                    inv_mat[col * k + c] = inv_mat[piv * k + c];
                    inv_mat[piv * k + c] = t2;
                }
            }
            const inv_p = gf_exp[@intCast(255 - gf_log[@intCast(sub_mat[col * k + col])])];
            for (0..k) |c| {
                sub_mat[col * k + c] = gfMul(sub_mat[col * k + c], inv_p);
                inv_mat[col * k + c] = gfMul(inv_mat[col * k + c], inv_p);
            }
            for (0..k) |r| {
                if (r != col and sub_mat[r * k + col] != 0) {
                    const fac = sub_mat[r * k + col];
                    for (0..k) |c| {
                        sub_mat[r * k + c] ^= gfMul(fac, sub_mat[col * k + c]);
                        inv_mat[r * k + c] ^= gfMul(fac, inv_mat[col * k + c]);
                    }
                }
            }
        }

        for (0..k) |r| {
            const dst = rec[r * shard_sz ..][0..shard_sz];
            @memset(dst, 0);
            for (0..k) |c| {
                const coef = inv_mat[r * k + c];
                if (coef != 0) {
                    const lc = gf_log[@intCast(coef)];
                    const src = shards[surv[c] * shard_sz ..][0..shard_sz];
                    for (0..shard_sz) |idx| {
                        const sv = src[idx];
                        if (sv != 0) {
                            dst[idx] ^= @truncate(@as(u32, @intCast(gf_exp[@intCast(lc + gf_log[sv])])));
                        }
                    }
                }
            }
        }

        var h: i64 = 0;
        for (0..k * shard_sz) |idx| {
            if (rec[idx] != data[idx]) {
                try writer.interface.print("-1\n", .{});
                try writer.interface.flush();
                return error.VerifyFailed;
            }
            if ((idx & 31) == 0) {
                h = @rem(h * 131 + @as(i64, rec[idx]), mod_v);
            }
        }
        reconstructed_bytes += @intCast(k * shard_sz);
        ck = @rem(ck * 31 + h, mod_v);
    }

    try writer.interface.print("{d}\n{d}\n", .{ reconstructed_bytes, ck });
    try writer.interface.flush();
}
