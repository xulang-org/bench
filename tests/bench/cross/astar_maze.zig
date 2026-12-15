const std = @import("std");

const Heap = struct {
    f: []i64,
    n: []i64,
    len: usize,

    fn push(self: *Heap, fval: i64, node: i64) void {
        var i = self.len;
        self.len += 1;
        self.f[i] = fval;
        self.n[i] = node;
        while (i > 0) {
            const p = (i - 1) / 2;
            if (self.f[p] > self.f[i] or (self.f[p] == self.f[i] and self.n[p] > self.n[i])) {
                const tf = self.f[p];
                self.f[p] = self.f[i];
                self.f[i] = tf;
                const tn = self.n[p];
                self.n[p] = self.n[i];
                self.n[i] = tn;
                i = p;
            } else {
                break;
            }
        }
    }

    fn pop(self: *Heap) i64 {
        const top = self.n[0];
        self.len -= 1;
        const sz = self.len;
        if (sz > 0) {
            self.f[0] = self.f[sz];
            self.n[0] = self.n[sz];
            var i: usize = 0;
            while (true) {
                const l = 2 * i + 1;
                if (l >= sz) break;
                const r = l + 1;
                var best = l;
                if (r < sz and (self.f[r] < self.f[l] or (self.f[r] == self.f[l] and self.n[r] < self.n[l]))) {
                    best = r;
                }
                if (self.f[best] < self.f[i] or (self.f[best] == self.f[i] and self.n[best] < self.n[i])) {
                    const tf = self.f[i];
                    self.f[i] = self.f[best];
                    self.f[best] = tf;
                    const tn = self.n[i];
                    self.n[i] = self.n[best];
                    self.n[best] = tn;
                    i = best;
                } else {
                    break;
                }
            }
        }
        return top;
    }
};

pub fn main(init: std.process.Init) !void {
    const W: i64 = 81;
    const H: i64 = 81;
    const N: usize = 6561;
    const INF: i64 = 1000000000;
    const start: usize = 82;
    const goal: usize = 79 * 81 + 79;
    const gx: i64 = 79;
    const gy: i64 = 79;

    const gpa = init.gpa;
    const grid = try gpa.alloc(i64, N);
    defer gpa.free(grid);
    const g_score = try gpa.alloc(i64, N);
    defer gpa.free(g_score);
    const closed = try gpa.alloc(i64, N);
    defer gpa.free(closed);
    const stk_x = try gpa.alloc(i64, N);
    defer gpa.free(stk_x);
    const stk_y = try gpa.alloc(i64, N);
    defer gpa.free(stk_y);
    const hf = try gpa.alloc(i64, 32768);
    defer gpa.free(hf);
    const hn = try gpa.alloc(i64, 32768);
    defer gpa.free(hn);

    var h = Heap{ .f = hf, .n = hn, .len = 0 };

    const dx = [4]i64{ 0, 0, -2, 2 };
    const dy = [4]i64{ -2, 2, 0, 0 };
    var dirs: [4]usize = undefined;

    var sum_d: i64 = 0;
    var poly_d: i64 = 0;
    for (0..60) |m| {
        var rng: i64 = 100003 + @as(i64, @intCast(m)) * 9973;
        for (0..N) |i| {
            grid[i] = 1;
            g_score[i] = INF;
            closed[i] = 0;
        }
        grid[start] = 0;
        var sp: usize = 1;
        stk_x[0] = 1;
        stk_y[0] = 1;
        while (sp > 0) {
            const cx = stk_x[sp - 1];
            const cy = stk_y[sp - 1];
            var dc: usize = 0;
            for (0..4) |d| {
                const nx = cx + dx[d];
                const ny = cy + dy[d];
                if (nx >= 1 and nx <= W - 2 and ny >= 1 and ny <= H - 2 and grid[@intCast(ny * W + nx)] == 1) {
                    dirs[dc] = d;
                    dc += 1;
                }
            }
            if (dc == 0) {
                sp -= 1;
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const pick = dirs[@intCast(@rem(rng, @as(i64, @intCast(dc))))];
                const nx = cx + dx[pick];
                const ny = cy + dy[pick];
                const mx = @divTrunc(cx + nx, 2);
                const my = @divTrunc(cy + ny, 2);
                grid[@intCast(my * W + mx)] = 0;
                grid[@intCast(ny * W + nx)] = 0;
                stk_x[sp] = nx;
                stk_y[sp] = ny;
                sp += 1;
            }
        }

        var y: usize = 1;
        while (y < H - 1) : (y += 1) {
            var x: usize = 1;
            while (x < W - 1) : (x += 1) {
                const idx = y * @as(usize, W) + x;
                if (grid[idx] == 1) {
                    if ((grid[idx - 1] == 0 and grid[idx + 1] == 0) or (grid[idx - @as(usize, W)] == 0 and grid[idx + @as(usize, W)] == 0)) {
                        rng = (rng * 1103515245 + 12345) & 2147483647;
                        if (@rem(rng, 100) < 12) {
                            grid[idx] = 0;
                        }
                    }
                }
            }
        }

        g_score[start] = 0;
        h.len = 0;
        h.push(156, @intCast(start));
        var ans: i64 = -1;
        while (h.len > 0) {
            const u_i = h.pop();
            const u: usize = @intCast(u_i);
            if (closed[u] != 0) continue;
            closed[u] = 1;
            if (u == goal) {
                ans = g_score[u];
                break;
            }
            const gu = g_score[u] + 1;
            const ux: i64 = @rem(u_i, W);
            const uy: i64 = @divTrunc(u_i, W);

            if (uy > 0) {
                const v = u - @as(usize, W);
                if (grid[v] == 0 and closed[v] == 0 and gu < g_score[v]) {
                    g_score[v] = gu;
                    var dhx = gx - ux;
                    if (dhx < 0) dhx = -dhx;
                    var dhy = gy - (uy - 1);
                    if (dhy < 0) dhy = -dhy;
                    h.push(gu + dhx + dhy, @intCast(v));
                }
            }
            if (uy + 1 < H) {
                const v = u + @as(usize, W);
                if (grid[v] == 0 and closed[v] == 0 and gu < g_score[v]) {
                    g_score[v] = gu;
                    var dhx = gx - ux;
                    if (dhx < 0) dhx = -dhx;
                    var dhy = gy - (uy + 1);
                    if (dhy < 0) dhy = -dhy;
                    h.push(gu + dhx + dhy, @intCast(v));
                }
            }
            if (ux > 0) {
                const v = u - 1;
                if (grid[v] == 0 and closed[v] == 0 and gu < g_score[v]) {
                    g_score[v] = gu;
                    var dhx = gx - (ux - 1);
                    if (dhx < 0) dhx = -dhx;
                    var dhy = gy - uy;
                    if (dhy < 0) dhy = -dhy;
                    h.push(gu + dhx + dhy, @intCast(v));
                }
            }
            if (ux + 1 < W) {
                const v = u + 1;
                if (grid[v] == 0 and closed[v] == 0 and gu < g_score[v]) {
                    g_score[v] = gu;
                    var dhx = gx - (ux + 1);
                    if (dhx < 0) dhx = -dhx;
                    var dhy = gy - uy;
                    if (dhy < 0) dhy = -dhy;
                    h.push(gu + dhx + dhy, @intCast(v));
                }
            }
        }
        sum_d += ans;
        poly_d = @rem(poly_d * 1000003 + ans, 1000000007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ sum_d, poly_d });
    try writer.interface.flush();
}
