const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1000000007;
    const w: usize = 256;
    const h: usize = 256;
    const npix = w * h;
    const nbytes = npix * 4;

    const src = try alloc.alloc(i64, nbytes);
    defer alloc.free(src);
    const dec = try alloc.alloc(i64, nbytes);
    defer alloc.free(dec);
    const enc = try alloc.alloc(i64, 14 + npix * 5 + 8);
    defer alloc.free(enc);

    var rng: i64 = 77889901;
    var y: usize = 0;
    while (y < h) : (y += 1) {
        var x: usize = 0;
        while (x < w) : (x += 1) {
            const idx = (y * w + x) * 4;
            const xi: i64 = @intCast(x);
            const yi: i64 = @intCast(y);
            if (y >= 40 and y < 100 and x >= 32 and x < 160) {
                const band = (xi >> 4) & 3;
                src[idx] = 40 + band * 20;
                src[idx + 1] = 120 + band * 15;
                src[idx + 2] = 200 - band * 10;
                src[idx + 3] = 255;
            } else if (y >= 110 and y < 200) {
                src[idx] = (xi + yi) & 255;
                src[idx + 1] = (xi * 2 + yi) & 255;
                src[idx + 2] = (yi * 2 + (xi >> 1)) & 255;
                src[idx + 3] = 255;
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                src[idx] = (xi ^ (rng >> 8)) & 255;
                src[idx + 1] = (yi ^ (rng >> 12)) & 255;
                src[idx + 2] = ((xi + yi) ^ (rng >> 16)) & 255;
                src[idx + 3] = if ((rng & 7) == 0) (128 + ((rng >> 4) & 127)) else 255;
            }
        }
    }

    var idx_r: [64]i64 = undefined;
    var idx_g: [64]i64 = undefined;
    var idx_b: [64]i64 = undefined;
    var idx_a: [64]i64 = undefined;
    var total_encoded: i64 = 0;
    var ck: i64 = 0;

    var pass: i64 = 0;
    while (pass < 16) : (pass += 1) {
        var i: usize = 0;
        while (i < nbytes) : (i += 1) {
            src[i] = (src[i] + ((@as(i64, @intCast(i)) + pass) & 1)) & 255;
        }

        enc[0] = 113;
        enc[1] = 111;
        enc[2] = 105;
        enc[3] = 102;
        enc[4] = 0;
        enc[5] = 0;
        enc[6] = 1;
        enc[7] = 0;
        enc[8] = 0;
        enc[9] = 0;
        enc[10] = 1;
        enc[11] = 0;
        enc[12] = 4;
        enc[13] = 0;
        var ep: usize = 14;

        @memset(&idx_r, 0);
        @memset(&idx_g, 0);
        @memset(&idx_b, 0);
        @memset(&idx_a, 0);
        var pr: i64 = 0;
        var pg: i64 = 0;
        var pb: i64 = 0;
        var pa: i64 = 255;
        var run: i64 = 0;

        var p: usize = 0;
        while (p < npix) : (p += 1) {
            const off = p * 4;
            const r = src[off];
            const g = src[off + 1];
            const b = src[off + 2];
            const a = src[off + 3];
            if (r == pr and g == pg and b == pb and a == pa) {
                run += 1;
                if (run == 62 or p == npix - 1) {
                    enc[ep] = 192 | (run - 1);
                    ep += 1;
                    run = 0;
                }
            } else {
                if (run > 0) {
                    enc[ep] = 192 | (run - 1);
                    ep += 1;
                    run = 0;
                }
                const hp: usize = @intCast((r * 3 + g * 5 + b * 7 + a * 11) & 63);
                if (idx_r[hp] == r and idx_g[hp] == g and idx_b[hp] == b and idx_a[hp] == a) {
                    enc[ep] = @intCast(hp);
                    ep += 1;
                } else {
                    idx_r[hp] = r;
                    idx_g[hp] = g;
                    idx_b[hp] = b;
                    idx_a[hp] = a;
                    if (a == pa) {
                        var vr = r - pr;
                        if (vr > 127) vr -= 256 else if (vr < -128) vr += 256;
                        var vg = g - pg;
                        if (vg > 127) vg -= 256 else if (vg < -128) vg += 256;
                        var vb = b - pb;
                        if (vb > 127) vb -= 256 else if (vb < -128) vb += 256;
                        const vg_r = vr - vg;
                        const vg_b = vb - vg;
                        if (vr > -3 and vr < 2 and vg > -3 and vg < 2 and vb > -3 and vb < 2) {
                            enc[ep] = 64 | ((vr + 2) << 4) | ((vg + 2) << 2) | (vb + 2);
                            ep += 1;
                        } else if (vg_r > -9 and vg_r < 8 and vg > -33 and vg < 32 and vg_b > -9 and vg_b < 8) {
                            enc[ep] = 128 | (vg + 32);
                            enc[ep + 1] = ((vg_r + 8) << 4) | (vg_b + 8);
                            ep += 2;
                        } else {
                            enc[ep] = 254;
                            enc[ep + 1] = r;
                            enc[ep + 2] = g;
                            enc[ep + 3] = b;
                            ep += 4;
                        }
                    } else {
                        enc[ep] = 255;
                        enc[ep + 1] = r;
                        enc[ep + 2] = g;
                        enc[ep + 3] = b;
                        enc[ep + 4] = a;
                        ep += 5;
                    }
                }
            }
            pr = r;
            pg = g;
            pb = b;
            pa = a;
        }
        i = 0;
        while (i < 7) : (i += 1) {
            enc[ep + i] = 0;
        }
        enc[ep + 7] = 1;
        ep += 8;
        total_encoded += @intCast(ep);

        @memset(&idx_r, 0);
        @memset(&idx_g, 0);
        @memset(&idx_b, 0);
        @memset(&idx_a, 0);
        var dp: usize = 14;
        const end_lim = ep - 8;
        var r: i64 = 0;
        var g: i64 = 0;
        var b: i64 = 0;
        var a: i64 = 255;
        run = 0;
        p = 0;
        while (p < npix) : (p += 1) {
            if (run > 0) {
                run -= 1;
            } else if (dp < end_lim) {
                const b1 = enc[dp];
                dp += 1;
                if (b1 == 254) {
                    r = enc[dp];
                    g = enc[dp + 1];
                    b = enc[dp + 2];
                    dp += 3;
                } else if (b1 == 255) {
                    r = enc[dp];
                    g = enc[dp + 1];
                    b = enc[dp + 2];
                    a = enc[dp + 3];
                    dp += 4;
                } else {
                    const tag = b1 & 192;
                    if (tag == 0) {
                        const u: usize = @intCast(b1);
                        r = idx_r[u];
                        g = idx_g[u];
                        b = idx_b[u];
                        a = idx_a[u];
                    } else if (tag == 64) {
                        r = (r + ((b1 >> 4) & 3) - 2) & 255;
                        g = (g + ((b1 >> 2) & 3) - 2) & 255;
                        b = (b + (b1 & 3) - 2) & 255;
                    } else if (tag == 128) {
                        const b2 = enc[dp];
                        dp += 1;
                        const vg = (b1 & 63) - 32;
                        r = (r + vg - 8 + ((b2 >> 4) & 15)) & 255;
                        g = (g + vg) & 255;
                        b = (b + vg - 8 + (b2 & 15)) & 255;
                    } else {
                        run = b1 & 63;
                    }
                }
                const hp: usize = @intCast((r * 3 + g * 5 + b * 7 + a * 11) & 63);
                idx_r[hp] = r;
                idx_g[hp] = g;
                idx_b[hp] = b;
                idx_a[hp] = a;
            }
            const off = p * 4;
            dec[off] = r;
            dec[off + 1] = g;
            dec[off + 2] = b;
            dec[off + 3] = a;
        }

        var h_sum: i64 = @intCast(ep);
        i = 0;
        while (i < nbytes) : (i += 1) {
            if (dec[i] != src[i]) return error.VerifyFailed;
            if ((i & 15) == 0) h_sum = @rem(h_sum * 131 + dec[i], mod_v);
        }
        ck = @rem(ck * 31 + h_sum, mod_v);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_encoded, ck });
    try writer.interface.flush();
}
