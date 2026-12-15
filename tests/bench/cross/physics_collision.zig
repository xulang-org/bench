const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

fn isqrt64(n: i64) i64 {
    if (n <= 0) return 0;
    var x = n;
    var y = (x + 1) >> 1;
    while (y < x) {
        x = y;
        y = (x + @divTrunc(n, x)) >> 1;
    }
    return x;
}

fn sdiv(num: i64, den: i64) i64 {
    return @divTrunc(num, den);
}

pub fn main(init: std.process.Init) !void {
    const n: usize = 512;
    const arena: i64 = 65536;
    var rng: i64 = 62626262;

    var px: [n]i64 = undefined;
    var py: [n]i64 = undefined;
    var vx: [n]i64 = undefined;
    var vy: [n]i64 = undefined;
    var rad: [n]i64 = undefined;
    var nxt_b: [n]i32 = undefined;

    for (0..n) |i| {
        const row: i64 = @intCast(i / 32);
        const col: i64 = @intCast(i % 32);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        px[i] = 1024 + col * 2000 + @rem(rng, 200);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        py[i] = 1024 + row * 4000 + @rem(rng, 200);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        vx[i] = @rem(rng, 321) - 160;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        vy[i] = @rem(rng, 321) - 160;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        rad[i] = 384 + @rem(rng, 257);
        nxt_b[i] = -1;
    }

    var head: [256]i32 = undefined;
    var collisions: i64 = 0;

    for (0..500) |_| {
        @memset(&head, -1);
        for (0..n) |i| {
            var x = px[i] + vx[i];
            var y = py[i] + vy[i];
            const r = rad[i];
            if (x < r) {
                x = r;
                vx[i] = -vx[i];
            } else if (x > arena - r) {
                x = arena - r;
                vx[i] = -vx[i];
            }
            if (y < r) {
                y = r;
                vy[i] = -vy[i];
            } else if (y > arena - r) {
                y = arena - r;
                vy[i] = -vy[i];
            }
            px[i] = x;
            py[i] = y;
            var cx: usize = @intCast(x >> 12);
            var cy: usize = @intCast(y >> 12);
            if (cx > 15) cx = 15;
            if (cy > 15) cy = 15;
            const cell = (cy << 4) | cx;
            nxt_b[i] = head[cell];
            head[cell] = @intCast(i);
        }

        for (0..n) |i| {
            var cx: usize = @intCast(px[i] >> 12);
            var cy: usize = @intCast(py[i] >> 12);
            if (cx > 15) cx = 15;
            if (cy > 15) cy = 15;
            const y0: usize = if (cy > 0) cy - 1 else 0;
            const y1: usize = if (cy < 15) cy + 1 else 15;
            const x0: usize = if (cx > 0) cx - 1 else 0;
            const x1: usize = if (cx < 15) cx + 1 else 15;

            var ny = y0;
            while (ny <= y1) : (ny += 1) {
                var nx = x0;
                while (nx <= x1) : (nx += 1) {
                    var j = head[(ny << 4) | nx];
                    while (j != -1) {
                        const ju: usize = @intCast(j);
                        if (ju > i) {
                            const dx = px[ju] - px[i];
                            const dy = py[ju] - py[i];
                            const rsum = rad[i] + rad[ju];
                            const dist2 = dx * dx + dy * dy;
                            if (dist2 < rsum * rsum and dist2 > 0) {
                                collisions += 1;
                                var dist = isqrt64(dist2);
                                if (dist < 1) dist = 1;
                                const half = (rsum - dist + 1) >> 1;
                                const sx = sdiv(dx * half, dist);
                                const sy = sdiv(dy * half, dist);
                                px[i] -= sx;
                                py[i] -= sy;
                                px[ju] += sx;
                                py[ju] += sy;
                                const vn = (vx[ju] - vx[i]) * dx + (vy[ju] - vy[i]) * dy;
                                if (vn < 0) {
                                    const ix = sdiv(vn * dx, dist2);
                                    const iy = sdiv(vn * dy, dist2);
                                    vx[i] += ix;
                                    vy[i] += iy;
                                    vx[ju] -= ix;
                                    vy[ju] -= iy;
                                }
                            }
                        }
                        j = nxt_b[ju];
                    }
                }
            }
        }
    }

    var ck: i64 = 0;
    for (0..n) |i| {
        const v = (px[i] + 100000) * 7 + (py[i] + 100000) * 13 + (vx[i] + 100000) * 17 + (vy[i] + 100000);
        ck = @rem(ck * 31 + @rem(v, MOD_V), MOD_V);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ collisions, ck });
    try writer.interface.flush();
}
