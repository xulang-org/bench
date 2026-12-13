const MOD_V: i64 = 1_000_000_007;
const N_TRIS: usize = 1536;
const MAX_NODES: usize = 4096;

struct Scene {
    v0x: [f64; N_TRIS], v0y: [f64; N_TRIS], v0z: [f64; N_TRIS],
    e1x: [f64; N_TRIS], e1y: [f64; N_TRIS], e1z: [f64; N_TRIS],
    e2x: [f64; N_TRIS], e2y: [f64; N_TRIS], e2z: [f64; N_TRIS],
    tmin_x: [f64; N_TRIS], tmin_y: [f64; N_TRIS], tmin_z: [f64; N_TRIS],
    tmax_x: [f64; N_TRIS], tmax_y: [f64; N_TRIS], tmax_z: [f64; N_TRIS],
    tcx: [f64; N_TRIS], tcy: [f64; N_TRIS], tcz: [f64; N_TRIS],
    order: [usize; N_TRIS],

    bmin_x: [f64; MAX_NODES], bmin_y: [f64; MAX_NODES], bmin_z: [f64; MAX_NODES],
    bmax_x: [f64; MAX_NODES], bmax_y: [f64; MAX_NODES], bmax_z: [f64; MAX_NODES],
    n_left: [i32; MAX_NODES], n_right: [i32; MAX_NODES],
    n_start: [usize; MAX_NODES], n_count: [usize; MAX_NODES],
    node_cnt: usize,
}

impl Scene {
    fn new() -> Self {
        Self {
            v0x: [0.0; N_TRIS], v0y: [0.0; N_TRIS], v0z: [0.0; N_TRIS],
            e1x: [0.0; N_TRIS], e1y: [0.0; N_TRIS], e1z: [0.0; N_TRIS],
            e2x: [0.0; N_TRIS], e2y: [0.0; N_TRIS], e2z: [0.0; N_TRIS],
            tmin_x: [0.0; N_TRIS], tmin_y: [0.0; N_TRIS], tmin_z: [0.0; N_TRIS],
            tmax_x: [0.0; N_TRIS], tmax_y: [0.0; N_TRIS], tmax_z: [0.0; N_TRIS],
            tcx: [0.0; N_TRIS], tcy: [0.0; N_TRIS], tcz: [0.0; N_TRIS],
            order: [0; N_TRIS],
            bmin_x: [0.0; MAX_NODES], bmin_y: [0.0; MAX_NODES], bmin_z: [0.0; MAX_NODES],
            bmax_x: [0.0; MAX_NODES], bmax_y: [0.0; MAX_NODES], bmax_z: [0.0; MAX_NODES],
            n_left: [-1; MAX_NODES], n_right: [-1; MAX_NODES],
            n_start: [0; MAX_NODES], n_count: [0; MAX_NODES],
            node_cnt: 0,
        }
    }

    fn build_node(&mut self, start: usize, count: usize) -> usize {
        let nid = self.node_cnt;
        self.node_cnt += 1;
        let (mut x0, mut y0, mut z0) = (1e30f64, 1e30f64, 1e30f64);
        let (mut x1, mut y1, mut z1) = (-1e30f64, -1e30f64, -1e30f64);
        let (mut cx0, mut cy0, mut cz0) = (1e30f64, 1e30f64, 1e30f64);
        let (mut cx1, mut cy1, mut cz1) = (-1e30f64, -1e30f64, -1e30f64);

        for i in start..(start + count) {
            let t = self.order[i];
            if self.tmin_x[t] < x0 { x0 = self.tmin_x[t]; }
            if self.tmin_y[t] < y0 { y0 = self.tmin_y[t]; }
            if self.tmin_z[t] < z0 { z0 = self.tmin_z[t]; }
            if self.tmax_x[t] > x1 { x1 = self.tmax_x[t]; }
            if self.tmax_y[t] > y1 { y1 = self.tmax_y[t]; }
            if self.tmax_z[t] > z1 { z1 = self.tmax_z[t]; }
            if self.tcx[t] < cx0 { cx0 = self.tcx[t]; }
            if self.tcy[t] < cy0 { cy0 = self.tcy[t]; }
            if self.tcz[t] < cz0 { cz0 = self.tcz[t]; }
            if self.tcx[t] > cx1 { cx1 = self.tcx[t]; }
            if self.tcy[t] > cy1 { cy1 = self.tcy[t]; }
            if self.tcz[t] > cz1 { cz1 = self.tcz[t]; }
        }
        self.bmin_x[nid] = x0; self.bmin_y[nid] = y0; self.bmin_z[nid] = z0;
        self.bmax_x[nid] = x1; self.bmax_y[nid] = y1; self.bmax_z[nid] = z1;

        if count <= 4 {
            self.n_left[nid] = -1; self.n_right[nid] = -1;
            self.n_start[nid] = start; self.n_count[nid] = count;
            return nid;
        }
        let (ex, ey, ez) = (cx1 - cx0, cy1 - cy0, cz1 - cz0);
        let axis = if ey > ex && ey >= ez { 1 } else if ez > ex && ez > ey { 2 } else { 0 };
        let mid = match axis { 0 => 0.5 * (cx0 + cx1), 1 => 0.5 * (cy0 + cy1), _ => 0.5 * (cz0 + cz1) };

        let mut i = start as isize;
        let mut j = (start + count - 1) as isize;
        while i <= j {
            let t = self.order[i as usize];
            let cval = match axis { 0 => self.tcx[t], 1 => self.tcy[t], _ => self.tcz[t] };
            if cval < mid {
                i += 1;
            } else {
                self.order.swap(i as usize, j as usize);
                j -= 1;
            }
        }
        let mut left_cnt = (i as usize) - start;
        if left_cnt == 0 || left_cnt == count { left_cnt = count / 2; }
        self.n_start[nid] = 0; self.n_count[nid] = 0;
        self.n_left[nid] = self.build_node(start, left_cnt) as i32;
        self.n_right[nid] = self.build_node(start + left_cnt, count - left_cnt) as i32;
        nid
    }
}

fn next_f(rng: &mut i64) -> f64 {
    *rng = (*rng * 1103515245 + 12345) & 2147483647;
    (((*rng >> 7) & 65535) as f64) / 65536.0
}

fn main() {
    let mut s = Box::new(Scene::new());
    let mut rng: i64 = 98765431;
    let mut idx = 0usize;
    for cl in 0usize..24 {
        let gx = ((cl % 4) as f64) - 1.5;
        let gy = (((cl / 4) % 3) as f64) - 1.0;
        let gz = ((cl / 12) as f64) - 0.5;
        let cx = gx * 4.4 + (next_f(&mut rng) - 0.5) * 1.1;
        let cy = gy * 4.2 + (next_f(&mut rng) - 0.5) * 1.1;
        let cz = gz * 6.5 + (next_f(&mut rng) - 0.5) * 1.4;
        for _ in 0..64 {
            let ax = cx + (next_f(&mut rng) - 0.5) * 3.8;
            let ay = cy + (next_f(&mut rng) - 0.5) * 3.6;
            let az = cz + (next_f(&mut rng) - 0.5) * 3.8;
            let bx = ax + (next_f(&mut rng) - 0.5) * 2.2 + 0.30;
            let by = ay + (next_f(&mut rng) - 0.5) * 2.2 - 0.22;
            let bz = az + (next_f(&mut rng) - 0.5) * 2.0 + 0.18;
            let dx = ax + (next_f(&mut rng) - 0.5) * 2.2 - 0.18;
            let dy = ay + (next_f(&mut rng) - 0.5) * 2.2 + 0.34;
            let dz = az + (next_f(&mut rng) - 0.5) * 2.0 - 0.26;
            s.v0x[idx] = ax; s.v0y[idx] = ay; s.v0z[idx] = az;
            s.e1x[idx] = bx - ax; s.e1y[idx] = by - ay; s.e1z[idx] = bz - az;
            s.e2x[idx] = dx - ax; s.e2y[idx] = dy - ay; s.e2z[idx] = dz - az;
            s.tmin_x[idx] = ax.min(bx).min(dx); s.tmax_x[idx] = ax.max(bx).max(dx);
            s.tmin_y[idx] = ay.min(by).min(dy); s.tmax_y[idx] = ay.max(by).max(dy);
            s.tmin_z[idx] = az.min(bz).min(dz); s.tmax_z[idx] = az.max(bz).max(dz);
            s.tcx[idx] = (ax + bx + dx) * (1.0 / 3.0);
            s.tcy[idx] = (ay + by + dy) * (1.0 / 3.0);
            s.tcz[idx] = (az + bz + dz) * (1.0 / 3.0);
            s.order[idx] = idx;
            idx += 1;
        }
    }

    let root = s.build_node(0, N_TRIS);
    let (ox, oy, oz) = (0.137f64, 0.271f64, -24.113f64);
    let mut hits: i64 = 0;
    let mut ck: i64 = 0;
    let mut stack = [0usize; 64];

    for py in 0..200 {
        let vy = ((py as f64) - 99.5) * 0.082 + 0.0013;
        for px in 0..200 {
            let vx = ((px as f64) - 99.5) * 0.088 + 0.0017;
            let vz = 24.0f64;
            let inv_len = 1.0 / (vx * vx + vy * vy + vz * vz).sqrt();
            let (dx, dy, dz) = (vx * inv_len, vy * inv_len, vz * inv_len);
            let (idx_x, idx_y, idx_z) = (1.0 / dx, 1.0 / dy, 1.0 / dz);

            let mut best_t = 1e30f64;
            let mut best_tri: i32 = -1;
            let mut sp = 1usize;
            stack[0] = root;
            while sp > 0 {
                sp -= 1;
                let nd = stack[sp];
                let tx1 = (s.bmin_x[nd] - ox) * idx_x;
                let tx2 = (s.bmax_x[nd] - ox) * idx_x;
                let (mut tmin, mut tmax) = if tx1 < tx2 { (tx1, tx2) } else { (tx2, tx1) };
                let ty1 = (s.bmin_y[nd] - oy) * idx_y;
                let ty2 = (s.bmax_y[nd] - oy) * idx_y;
                if ty1 < ty2 { if ty1 > tmin { tmin = ty1; } if ty2 < tmax { tmax = ty2; } }
                else { if ty2 > tmin { tmin = ty2; } if ty1 < tmax { tmax = ty1; } }
                let tz1 = (s.bmin_z[nd] - oz) * idx_z;
                let tz2 = (s.bmax_z[nd] - oz) * idx_z;
                if tz1 < tz2 { if tz1 > tmin { tmin = tz1; } if tz2 < tmax { tmax = tz2; } }
                else { if tz2 > tmin { tmin = tz2; } if tz1 < tmax { tmax = tz1; } }
                if tmax < 0.0 || tmin > tmax || tmin >= best_t { continue; }
                let cnt = s.n_count[nd];
                if cnt > 0 {
                    let st = s.n_start[nd];
                    for ii in st..(st + cnt) {
                        let ti = s.order[ii];
                        let px_v = dy * s.e2z[ti] - dz * s.e2y[ti];
                        let py_v = dz * s.e2x[ti] - dx * s.e2z[ti];
                        let pz_v = dx * s.e2y[ti] - dy * s.e2x[ti];
                        let det = s.e1x[ti] * px_v + s.e1y[ti] * py_v + s.e1z[ti] * pz_v;
                        if det > -1e-9 && det < 1e-9 { continue; }
                        let inv_det = 1.0 / det;
                        let (tvx, tvy, tvz) = (ox - s.v0x[ti], oy - s.v0y[ti], oz - s.v0z[ti]);
                        let u = (tvx * px_v + tvy * py_v + tvz * pz_v) * inv_det;
                        if u < 0.0 || u > 1.0 { continue; }
                        let qx = tvy * s.e1z[ti] - tvz * s.e1y[ti];
                        let qy = tvz * s.e1x[ti] - tvx * s.e1z[ti];
                        let qz = tvx * s.e1y[ti] - tvy * s.e1x[ti];
                        let v = (dx * qx + dy * qy + dz * qz) * inv_det;
                        if v < 0.0 || u + v > 1.0 { continue; }
                        let t = (s.e2x[ti] * qx + s.e2y[ti] * qy + s.e2z[ti] * qz) * inv_det;
                        if t > 1e-5 && t < best_t {
                            best_t = t;
                            best_tri = ti as i32;
                        }
                    }
                } else {
                    stack[sp] = s.n_right[nd] as usize; sp += 1;
                    stack[sp] = s.n_left[nd] as usize; sp += 1;
                }
            }
            if best_tri >= 0 {
                hits += 1;
                let tq = (best_t * 100.0).floor() as i64;
                ck = (ck * 31 + (best_tri as i64) * 13 + tq) % MOD_V;
            }
        }
    }
    println!("{}\n{}", hits, ck);
}
