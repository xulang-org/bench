const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

fn encCp(out: []i64, slen: *usize, cp: i64) void {
    if (cp < 128) {
        out[slen.*] = cp;
        slen.* += 1;
    } else if (cp < 2048) {
        out[slen.*] = 192 | (cp >> 6);
        slen.* += 1;
        out[slen.*] = 128 | (cp & 63);
        slen.* += 1;
    } else if (cp < 65536) {
        out[slen.*] = 224 | (cp >> 12);
        slen.* += 1;
        out[slen.*] = 128 | ((cp >> 6) & 63);
        slen.* += 1;
        out[slen.*] = 128 | (cp & 63);
        slen.* += 1;
    } else {
        out[slen.*] = 240 | (cp >> 18);
        slen.* += 1;
        out[slen.*] = 128 | ((cp >> 12) & 63);
        slen.* += 1;
        out[slen.*] = 128 | ((cp >> 6) & 63);
        slen.* += 1;
        out[slen.*] = 128 | (cp & 63);
        slen.* += 1;
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var rng: i64 = 246_801_357;
    const src = try alloc.alloc(i64, 65600);
    defer alloc.free(src);
    var n: usize = 0;

    while (n < 65520) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const r = @rem(rng, 100);
        if (r < 38) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const k = @rem(rng, 62);
            const cp: i64 = if (k < 26)
                65 + k
            else if (k < 52)
                97 + (k - 26)
            else
                48 + (k - 52);
            encCp(src, &n, cp);
        } else if (r < 52) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const w = @rem(rng, 6);
            if (w == 0) encCp(src, &n, 32) else if (w == 1) encCp(src, &n, 9) else if (w == 2) encCp(src, &n, 10) else if (w == 3) encCp(src, &n, 13) else if (w == 4) encCp(src, &n, 160) else encCp(src, &n, 12288);
        } else if (r < 64) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const g = @rem(rng, 3);
            var cp: i64 = undefined;
            if (g == 0) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                cp = 192 + @rem(rng, 62);
            } else if (g == 1) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                cp = 913 + @rem(rng, 40);
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                cp = 1040 + @rem(rng, 64);
            }
            encCp(src, &n, cp);
        } else if (r < 78) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            var cp: i64 = undefined;
            if ((rng & 3) == 0) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const qi = rng & 3;
                if (qi == 0) cp = 8216 else if (qi == 1) cp = 8217 else if (qi == 2) cp = 8220 else cp = 8221;
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                cp = 65281 + @rem(rng, 94);
            }
            encCp(src, &n, cp);
        } else if (r < 90) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            encCp(src, &n, 19968 + @rem(rng, 512));
        } else if (r < 97) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            encCp(src, &n, 128512 + @rem(rng, 64));
        } else {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const inv = @rem(rng, 4);
            if (inv == 0) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                src[n] = 128 + @rem(rng, 64);
                n += 1;
            } else if (inv == 1) {
                src[n] = 192;
                n += 1;
                src[n] = 175;
                n += 1;
            } else if (inv == 2) {
                src[n] = 237;
                n += 1;
                src[n] = 160;
                n += 1;
                src[n] = 128;
                n += 1;
            } else {
                src[n] = 244;
                n += 1;
                src[n] = 144;
                n += 1;
                src[n] = 128;
                n += 1;
                src[n] = 128;
                n += 1;
            }
        }
    }

    const out_buf = try alloc.alloc(i64, n * 3);
    defer alloc.free(out_buf);
    var total_out: i64 = 0;
    var ck: i64 = 0;

    for (0..40) |_| {
        var i: usize = 0;
        var olen: usize = 0;
        var in_ws: i32 = 1;
        while (i < n) {
            const b0 = src[i];
            var cp: i64 = 65533;
            var adv: usize = 1;
            if (b0 < 128) {
                cp = b0;
                adv = 1;
            } else if (b0 >= 194 and b0 <= 223) {
                if (i + 1 < n and (src[i + 1] & 192) == 128) {
                    cp = ((b0 & 31) << 6) | (src[i + 1] & 63);
                    adv = 2;
                }
            } else if (b0 >= 224 and b0 <= 239) {
                if (i + 2 < n and (src[i + 1] & 192) == 128 and (src[i + 2] & 192) == 128) {
                    const c = ((b0 & 15) << 12) | ((src[i + 1] & 63) << 6) | (src[i + 2] & 63);
                    if (c >= 2048 and (c < 55296 or c > 57343)) {
                        cp = c;
                        adv = 3;
                    }
                }
            } else if (b0 >= 240 and b0 <= 244) {
                if (i + 3 < n and (src[i + 1] & 192) == 128 and (src[i + 2] & 192) == 128 and (src[i + 3] & 192) == 128) {
                    const c = ((b0 & 7) << 18) | ((src[i + 1] & 63) << 12) | ((src[i + 2] & 63) << 6) | (src[i + 3] & 63);
                    if (c >= 65536 and c <= 1114111) {
                        cp = c;
                        adv = 4;
                    }
                }
            }
            i += adv;

            if (cp == 32 or cp == 9 or cp == 10 or cp == 13 or cp == 160 or cp == 12288) {
                if (in_ws == 0) {
                    out_buf[olen] = 32;
                    olen += 1;
                    in_ws = 1;
                }
                continue;
            }
            in_ws = 0;
            if (cp >= 65281 and cp <= 65374) {
                cp -= 65248;
            }
            if (cp >= 65 and cp <= 90) {
                cp += 32;
            } else if ((cp >= 192 and cp <= 214) or (cp >= 216 and cp <= 222)) {
                cp += 32;
            } else if ((cp >= 913 and cp <= 929) or (cp >= 931 and cp <= 939)) {
                cp += 32;
            } else if (cp >= 1040 and cp <= 1071) {
                cp += 32;
            } else if (cp == 8216 or cp == 8217) {
                cp = 39;
            } else if (cp == 8220 or cp == 8221) {
                cp = 34;
            }

            if (cp < 128) {
                out_buf[olen] = cp;
                olen += 1;
            } else if (cp < 2048) {
                out_buf[olen] = 192 | (cp >> 6);
                olen += 1;
                out_buf[olen] = 128 | (cp & 63);
                olen += 1;
            } else if (cp < 65536) {
                out_buf[olen] = 224 | (cp >> 12);
                olen += 1;
                out_buf[olen] = 128 | ((cp >> 6) & 63);
                olen += 1;
                out_buf[olen] = 128 | (cp & 63);
                olen += 1;
            } else {
                out_buf[olen] = 240 | (cp >> 18);
                olen += 1;
                out_buf[olen] = 128 | ((cp >> 12) & 63);
                olen += 1;
                out_buf[olen] = 128 | ((cp >> 6) & 63);
                olen += 1;
                out_buf[olen] = 128 | (cp & 63);
                olen += 1;
            }
        }

        var h: i64 = @intCast(olen);
        for (0..olen) |j| {
            h = @rem(h * 131 + out_buf[j], MOD_V);
        }
        total_out += @as(i64, @intCast(olen));
        ck = @rem(ck * 31 + h, MOD_V);
    }

    var stdout_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &stdout_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_out, ck });
    try writer.interface.flush();
}
