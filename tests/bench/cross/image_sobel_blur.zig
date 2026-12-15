const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const w: usize = 512;
    const h: usize = 512;
    const total_px = w * h;

    const img = try init.gpa.alloc(i64, total_px);
    defer init.gpa.free(img);
    const blur = try init.gpa.alloc(i64, total_px);
    defer init.gpa.free(blur);
    const edges = try init.gpa.alloc(i64, total_px);
    defer init.gpa.free(edges);
    @memset(edges, 0);

    var rng: i64 = 51515151;
    var y: usize = 0;
    while (y < h) : (y += 1) {
        var x: usize = 0;
        while (x < w) : (x += 1) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const xi: i64 = @intCast(x);
            const yi: i64 = @intCast(y);
            var v: i64 = ((xi * 3 + yi * 5) >> 3) & 255;
            const dx = xi - 256;
            const dy = yi - 256;
            if (dx * dx + dy * dy < 16384) {
                v = (v + 110) & 255;
            }
            if ((x >= 80 and x < 200 and y >= 80 and y < 220) or @rem((xi >> 5) + (yi >> 5), 4) == 0) {
                v = (v ^ 96) & 255;
            }
            img[y * w + x] = (v + (rng & 15)) & 255;
        }
    }

    var edge_cnt: i64 = 0;
    var p: usize = 0;
    while (p < 6) : (p += 1) {
        var x: usize = 0;
        while (x < w) : (x += 1) {
            blur[x] = img[x];
            blur[(h - 1) * w + x] = img[(h - 1) * w + x];
        }
        y = 1;
        while (y < h - 1) : (y += 1) {
            const row = y * w;
            blur[row] = img[row];
            blur[row + w - 1] = img[row + w - 1];
            x = 1;
            while (x < w - 1) : (x += 1) {
                const idx = row + x;
                const s = img[idx - w - 1] + 2 * img[idx - w] + img[idx - w + 1] +
                    2 * img[idx - 1] + 4 * img[idx] + 2 * img[idx + 1] +
                    img[idx + w - 1] + 2 * img[idx + w] + img[idx + w + 1];
                blur[idx] = s >> 4;
            }
        }
        y = 1;
        while (y < h - 1) : (y += 1) {
            const row = y * w;
            x = 1;
            while (x < w - 1) : (x += 1) {
                const idx = row + x;
                var gx = -blur[idx - w - 1] + blur[idx - w + 1] -
                    2 * blur[idx - 1] + 2 * blur[idx + 1] -
                    blur[idx + w - 1] + blur[idx + w + 1];
                var gy = -blur[idx - w - 1] - 2 * blur[idx - w] - blur[idx - w + 1] +
                    blur[idx + w - 1] + 2 * blur[idx + w] + blur[idx + w + 1];
                if (gx < 0) gx = -gx;
                if (gy < 0) gy = -gy;
                var mag = gx + gy;
                if (mag > 255) mag = 255;
                edges[idx] = mag;
                if (mag >= 64) {
                    edge_cnt += 1;
                }
            }
        }
        var i: usize = 0;
        while (i < total_px) : (i += 1) {
            img[i] = (blur[i] * 3 + edges[i]) >> 2;
        }
    }

    var ck: i64 = 0;
    var i: usize = 0;
    while (i < total_px) : (i += 1) {
        ck = @rem(ck * 131 + edges[i], mod_v);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ edge_cnt, ck });
    try writer.interface.flush();
}
