const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

pub fn main(init: std.process.Init) !void {
    const max_d: i32 = 120;
    const stride: usize = 241;
    const off: i32 = 120;

    const alloc = init.gpa;
    const v = try alloc.alloc(i32, stride);
    defer alloc.free(v);
    @memset(v, 0);

    const trace = try alloc.alloc(i32, (@as(usize, @intCast(max_d)) + 1) * stride);
    defer alloc.free(trace);
    @memset(trace, 0);

    var a: [200]i64 = undefined;
    var b: [300]i64 = undefined;
    var op_type: [600]i64 = undefined;
    var op_val: [600]i64 = undefined;

    var rng: i64 = 20260501;
    var total_edits: i64 = 0;
    var ck: i64 = 0;

    for (0..1200) |_| {
        const n: i32 = 200;
        for (0..@as(usize, @intCast(n))) |i| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const val = rng & 63;
            a[i] = val;
            b[i] = val;
        }
        var m: i32 = n;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const nmut: usize = @intCast(18 + @rem(rng, 11));
        for (0..nmut) |_| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const kind = @rem(rng, 3);
            if (kind == 0 and m > 120) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const pos: usize = @intCast(@rem(rng, m));
                const mu: usize = @intCast(m);
                var p = pos;
                while (p + 1 < mu) : (p += 1) {
                    b[p] = b[p + 1];
                }
                m -= 1;
            } else if (kind == 1 and m < 260) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const pos: usize = @intCast(@rem(rng, m + 1));
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const nv = rng & 63;
                var p: usize = @intCast(m);
                while (p > pos) : (p -= 1) {
                    b[p] = b[p - 1];
                }
                b[pos] = nv;
                m += 1;
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const pos: usize = @intCast(@rem(rng, m));
                rng = (rng * 1103515245 + 12345) & 2147483647;
                b[pos] = rng & 63;
            }
        }

        v[@intCast(off + 1)] = 0;
        var found_d: i32 = -1;
        var d: i32 = 0;
        while (d <= max_d) : (d += 1) {
            const tbase: usize = @as(usize, @intCast(d)) * stride;
            var k: i32 = -d;
            while (k <= d) : (k += 2) {
                var x: i32 = undefined;
                if (k == -d or (k != d and v[@intCast(off + k - 1)] < v[@intCast(off + k + 1)])) {
                    x = v[@intCast(off + k + 1)];
                } else {
                    x = v[@intCast(off + k - 1)] + 1;
                }
                var y = x - k;
                while (x < n and y < m and a[@intCast(x)] == b[@intCast(y)]) {
                    x += 1;
                    y += 1;
                }
                v[@intCast(off + k)] = x;
                trace[tbase + @as(usize, @intCast(off + k))] = x;
                if (x >= n and y >= m) {
                    found_d = d;
                    break;
                }
            }
            if (found_d >= 0) break;
        }

        var x: i32 = n;
        var y: i32 = m;
        var oc: usize = 0;
        var bd: i32 = found_d;
        while (bd > 0) : (bd -= 1) {
            const pbase: usize = @as(usize, @intCast(bd - 1)) * stride;
            const k = x - y;
            const prev_k: i32 = if (k == -bd or (k != bd and trace[pbase + @as(usize, @intCast(off + k - 1))] < trace[pbase + @as(usize, @intCast(off + k + 1))]))
                k + 1
            else
                k - 1;
            const prev_x = trace[pbase + @as(usize, @intCast(off + prev_k))];
            const prev_y = prev_x - prev_k;
            while (x > prev_x and y > prev_y) {
                op_type[oc] = 0;
                op_val[oc] = a[@intCast(x - 1)];
                oc += 1;
                x -= 1;
                y -= 1;
            }
            if (x == prev_x) {
                op_type[oc] = 1;
                op_val[oc] = b[@intCast(y - 1)];
                oc += 1;
                y -= 1;
            } else {
                op_type[oc] = 2;
                op_val[oc] = a[@intCast(x - 1)];
                oc += 1;
                x -= 1;
            }
        }
        while (x > 0 and y > 0) {
            op_type[oc] = 0;
            op_val[oc] = a[@intCast(x - 1)];
            oc += 1;
            x -= 1;
            y -= 1;
        }

        total_edits += found_d;
        var sh: i64 = found_d;
        for (0..oc) |j| {
            sh = @rem(sh * 131 + op_type[j] * 67 + op_val[j], MOD_V);
        }
        ck = @rem(ck * 31 + sh, MOD_V);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_edits, ck });
    try writer.interface.flush();
}
