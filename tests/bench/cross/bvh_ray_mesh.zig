const std = @import("std");

const MOD_V: i64 = 1_000_000_007;
const N_TRIS: usize = 1536;
const MAX_NODES: usize = 4096;

const Scene = struct {
    v0x: [N_TRIS]f64 = @splat(0.0),
    v0y: [N_TRIS]f64 = @splat(0.0),
    v0z: [N_TRIS]f64 = @splat(0.0),
    e1x: [N_TRIS]f64 = @splat(0.0),
    e1y: [N_TRIS]f64 = @splat(0.0),
    e1z: [N_TRIS]f64 = @splat(0.0),
    e2x: [N_TRIS]f64 = @splat(0.0),
    e2y: [N_TRIS]f64 = @splat(0.0),
    e2z: [N_TRIS]f64 = @splat(0.0),
    tmin_x: [N_TRIS]f64 = @splat(0.0),
    tmin_y: [N_TRIS]f64 = @splat(0.0),
    tmin_z: [N_TRIS]f64 = @splat(0.0),
    tmax_x: [N_TRIS]f64 = @splat(0.0),
    tmax_y: [N_TRIS]f64 = @splat(0.0),
    tmax_z: [N_TRIS]f64 = @splat(0.0),
    tcx: [N_TRIS]f64 = @splat(0.0),
    tcy: [N_TRIS]f64 = @splat(0.0),
    tcz: [N_TRIS]f64 = @splat(0.0),
    order: [N_TRIS]usize = @splat(0),

    bmin_x: [MAX_NODES]f64 = @splat(0.0),
    bmin_y: [MAX_NODES]f64 = @splat(0.0),
    bmin_z: [MAX_NODES]f64 = @splat(0.0),
    bmax_x: [MAX_NODES]f64 = @splat(0.0),
    bmax_y: [MAX_NODES]f64 = @splat(0.0),
    bmax_z: [MAX_NODES]f64 = @splat(0.0),
    n_left: [MAX_NODES]i32 = @splat(-1),
    n_right: [MAX_NODES]i32 = @splat(-1),
    n_start: [MAX_NODES]usize = @splat(0),
    n_count: [MAX_NODES]usize = @splat(0),
    node_cnt: usize = 0,

    fn buildNode(self: *Scene, start: usize, count: usize) usize {
        const nid = self.node_cnt;
        self.node_cnt += 1;
        var x0: f64 = 1e30;
        var y0: f64 = 1e30;
        var z0: f64 = 1e30;
        var x1: f64 = -1e30;
        var y1: f64 = -1e30;
        var z1: f64 = -1e30;
        var cx0: f64 = 1e30;
        var cy0: f64 = 1e30;
        var cz0: f64 = 1e30;
        var cx1: f64 = -1e30;
        var cy1: f64 = -1e30;
        var cz1: f64 = -1e30;

        var i = start;
        while (i < start + count) : (i += 1) {
            const t = self.order[i];
            if (self.tmin_x[t] < x0) x0 = self.tmin_x[t];
            if (self.tmin_y[t] < y0) y0 = self.tmin_y[t];
            if (self.tmin_z[t] < z0) z0 = self.tmin_z[t];
            if (self.tmax_x[t] > x1) x1 = self.tmax_x[t];
            if (self.tmax_y[t] > y1) y1 = self.tmax_y[t];
            if (self.tmax_z[t] > z1) z1 = self.tmax_z[t];
            if (self.tcx[t] < cx0) cx0 = self.tcx[t];
            if (self.tcy[t] < cy0) cy0 = self.tcy[t];
            if (self.tcz[t] < cz0) cz0 = self.tcz[t];
            if (self.tcx[t] > cx1) cx1 = self.tcx[t];
            if (self.tcy[t] > cy1) cy1 = self.tcy[t];
            if (self.tcz[t] > cz1) cz1 = self.tcz[t];
        }
        self.bmin_x[nid] = x0;
        self.bmin_y[nid] = y0;
        self.bmin_z[nid] = z0;
        self.bmax_x[nid] = x1;
        self.bmax_y[nid] = y1;
        self.bmax_z[nid] = z1;

        if (count <= 4) {
            self.n_left[nid] = -1;
            self.n_right[nid] = -1;
            self.n_start[nid] = start;
            self.n_count[nid] = count;
            return nid;
        }
        const ex = cx1 - cx0;
        const ey = cy1 - cy0;
        const ez = cz1 - cz0;
        var axis: u8 = 0;
        if (ey > ex and ey >= ez) {
            axis = 1;
        } else if (ez > ex and ez > ey) {
            axis = 2;
        }
        const mid: f64 = if (axis == 0) 0.5 * (cx0 + cx1) else if (axis == 1) 0.5 * (cy0 + cy1) else 0.5 * (cz0 + cz1);

        var pi: isize = @intCast(start);
        var pj: isize = @intCast(start + count - 1);
        while (pi <= pj) {
            const t = self.order[@intCast(pi)];
            const cval: f64 = if (axis == 0) self.tcx[t] else if (axis == 1) self.tcy[t] else self.tcz[t];
            if (cval < mid) {
                pi += 1;
            } else {
                const ui: usize = @intCast(pi);
                const uj: usize = @intCast(pj);
                const tmp = self.order[ui];
                self.order[ui] = self.order[uj];
                self.order[uj] = tmp;
                pj -= 1;
            }
        }
        var left_cnt: usize = @as(usize, @intCast(pi)) - start;
        if (left_cnt == 0 or left_cnt == count) left_cnt = count / 2;
        self.n_start[nid] = 0;
        self.n_count[nid] = 0;
        self.n_left[nid] = @intCast(self.buildNode(start, left_cnt));
        self.n_right[nid] = @intCast(self.buildNode(start + left_cnt, count - left_cnt));
        return nid;
    }
};

fn nextF(rng: *i64) f64 {
    rng.* = (rng.* * 1103515245 + 12345) & 2147483647;
    return @as(f64, @floatFromInt((rng.* >> 7) & 65535)) / 65536.0;
}

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const s = try alloc.create(Scene);
    defer alloc.destroy(s);
    s.* = .{};

    var rng: i64 = 98765431;
    var idx: usize = 0;
    var cl: usize = 0;
    while (cl < 24) : (cl += 1) {
        const gx: f64 = @as(f64, @floatFromInt(cl % 4)) - 1.5;
        const gy: f64 = @as(f64, @floatFromInt((cl / 4) % 3)) - 1.0;
        const gz: f64 = @as(f64, @floatFromInt(cl / 12)) - 0.5;
        const cx = gx * 4.4 + (nextF(&rng) - 0.5) * 1.1;
        const cy = gy * 4.2 + (nextF(&rng) - 0.5) * 1.1;
        const cz = gz * 6.5 + (nextF(&rng) - 0.5) * 1.4;
        var k: usize = 0;
        while (k < 64) : (k += 1) {
            const ax = cx + (nextF(&rng) - 0.5) * 3.8;
            const ay = cy + (nextF(&rng) - 0.5) * 3.6;
            const az = cz + (nextF(&rng) - 0.5) * 3.8;
            const bx = ax + (nextF(&rng) - 0.5) * 2.2 + 0.30;
            const by = ay + (nextF(&rng) - 0.5) * 2.2 - 0.22;
            const bz = az + (nextF(&rng) - 0.5) * 2.0 + 0.18;
            const dx = ax + (nextF(&rng) - 0.5) * 2.2 - 0.18;
            const dy = ay + (nextF(&rng) - 0.5) * 2.2 + 0.34;
            const dz = az + (nextF(&rng) - 0.5) * 2.0 - 0.26;
            s.v0x[idx] = ax;
            s.v0y[idx] = ay;
            s.v0z[idx] = az;
            s.e1x[idx] = bx - ax;
            s.e1y[idx] = by - ay;
            s.e1z[idx] = bz - az;
            s.e2x[idx] = dx - ax;
            s.e2y[idx] = dy - ay;
            s.e2z[idx] = dz - az;
            s.tmin_x[idx] = @min(ax, @min(bx, dx));
            s.tmax_x[idx] = @max(ax, @max(bx, dx));
            s.tmin_y[idx] = @min(ay, @min(by, dy));
            s.tmax_y[idx] = @max(ay, @max(by, dy));
            s.tmin_z[idx] = @min(az, @min(bz, dz));
            s.tmax_z[idx] = @max(az, @max(bz, dz));
            s.tcx[idx] = (ax + bx + dx) * (1.0 / 3.0);
            s.tcy[idx] = (ay + by + dy) * (1.0 / 3.0);
            s.tcz[idx] = (az + bz + dz) * (1.0 / 3.0);
            s.order[idx] = idx;
            idx += 1;
        }
    }

    const root = s.buildNode(0, N_TRIS);
    const ox: f64 = 0.137;
    const oy: f64 = 0.271;
    const oz: f64 = -24.113;
    var hits: i64 = 0;
    var ck: i64 = 0;
    var stack: [64]usize = @splat(0);

    var py: usize = 0;
    while (py < 200) : (py += 1) {
        const vy = (@as(f64, @floatFromInt(py)) - 99.5) * 0.082 + 0.0013;
        var px: usize = 0;
        while (px < 200) : (px += 1) {
            const vx = (@as(f64, @floatFromInt(px)) - 99.5) * 0.088 + 0.0017;
            const vz: f64 = 24.0;
            const inv_len = 1.0 / @sqrt(vx * vx + vy * vy + vz * vz);
            const dx = vx * inv_len;
            const dy = vy * inv_len;
            const dz = vz * inv_len;
            const idx_x = 1.0 / dx;
            const idx_y = 1.0 / dy;
            const idx_z = 1.0 / dz;

            var best_t: f64 = 1e30;
            var best_tri: i32 = -1;
            var sp: usize = 1;
            stack[0] = root;
            while (sp > 0) {
                sp -= 1;
                const nd = stack[sp];
                const tx1 = (s.bmin_x[nd] - ox) * idx_x;
                const tx2 = (s.bmax_x[nd] - ox) * idx_x;
                var tmin = if (tx1 < tx2) tx1 else tx2;
                var tmax = if (tx1 < tx2) tx2 else tx1;
                const ty1 = (s.bmin_y[nd] - oy) * idx_y;
                const ty2 = (s.bmax_y[nd] - oy) * idx_y;
                if (ty1 < ty2) {
                    if (ty1 > tmin) tmin = ty1;
                    if (ty2 < tmax) tmax = ty2;
                } else {
                    if (ty2 > tmin) tmin = ty2;
                    if (ty1 < tmax) tmax = ty1;
                }
                const tz1 = (s.bmin_z[nd] - oz) * idx_z;
                const tz2 = (s.bmax_z[nd] - oz) * idx_z;
                if (tz1 < tz2) {
                    if (tz1 > tmin) tmin = tz1;
                    if (tz2 < tmax) tmax = tz2;
                } else {
                    if (tz2 > tmin) tmin = tz2;
                    if (tz1 < tmax) tmax = tz1;
                }
                if (tmax < 0.0 or tmin > tmax or tmin >= best_t) continue;
                const cnt = s.n_count[nd];
                if (cnt > 0) {
                    const st = s.n_start[nd];
                    var ii = st;
                    while (ii < st + cnt) : (ii += 1) {
                        const ti = s.order[ii];
                        const px_v = dy * s.e2z[ti] - dz * s.e2y[ti];
                        const py_v = dz * s.e2x[ti] - dx * s.e2z[ti];
                        const pz_v = dx * s.e2y[ti] - dy * s.e2x[ti];
                        const det = s.e1x[ti] * px_v + s.e1y[ti] * py_v + s.e1z[ti] * pz_v;
                        if (det > -1e-9 and det < 1e-9) continue;
                        const inv_det = 1.0 / det;
                        const tvx = ox - s.v0x[ti];
                        const tvy = oy - s.v0y[ti];
                        const tvz = oz - s.v0z[ti];
                        const u = (tvx * px_v + tvy * py_v + tvz * pz_v) * inv_det;
                        if (u < 0.0 or u > 1.0) continue;
                        const qx = tvy * s.e1z[ti] - tvz * s.e1y[ti];
                        const qy = tvz * s.e1x[ti] - tvx * s.e1z[ti];
                        const qz = tvx * s.e1y[ti] - tvy * s.e1x[ti];
                        const v = (dx * qx + dy * qy + dz * qz) * inv_det;
                        if (v < 0.0 or u + v > 1.0) continue;
                        const t = (s.e2x[ti] * qx + s.e2y[ti] * qy + s.e2z[ti] * qz) * inv_det;
                        if (t > 1e-5 and t < best_t) {
                            best_t = t;
                            best_tri = @intCast(ti);
                        }
                    }
                } else {
                    stack[sp] = @intCast(s.n_right[nd]);
                    sp += 1;
                    stack[sp] = @intCast(s.n_left[nd]);
                    sp += 1;
                }
            }
            if (best_tri >= 0) {
                hits += 1;
                const tq: i64 = @intFromFloat(@floor(best_t * 100.0));
                ck = @rem(ck * 31 + @as(i64, best_tri) * 13 + tq, MOD_V);
            }
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ hits, ck });
    try writer.interface.flush();
}
