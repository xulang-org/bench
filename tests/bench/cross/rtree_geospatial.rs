struct RTree {
    is_leaf: Vec<i32>,
    count: Vec<usize>,
    parent: Vec<i32>,
    x1: Vec<i64>,
    y1: Vec<i64>,
    x2: Vec<i64>,
    y2: Vec<i64>,
    children: Vec<i32>,
    n_nodes: usize,
    root: usize,
}

impl RTree {
    fn new(max_nodes: usize) -> Self {
        let mut is_leaf = vec![0i32; max_nodes];
        is_leaf[0] = 1;
        Self {
            is_leaf,
            count: vec![0; max_nodes],
            parent: vec![-1; max_nodes],
            x1: vec![0; max_nodes],
            y1: vec![0; max_nodes],
            x2: vec![0; max_nodes],
            y2: vec![0; max_nodes],
            children: vec![-1; max_nodes * 16],
            n_nodes: 1,
            root: 0,
        }
    }

    fn recompute_bbox(&mut self, node: usize, bx1: &[i64], by1: &[i64], bx2: &[i64], by2: &[i64]) {
        let cnt = self.count[node];
        if cnt == 0 {
            return;
        }
        let off = node * 16;
        let is_lf = self.is_leaf[node] == 1;
        let (mut mx1, mut my1, mut mx2, mut my2) = (2_000_000_000i64, 2_000_000_000i64, -2_000_000_000i64, -2_000_000_000i64);
        for i in 0..cnt {
            let cid = self.children[off + i] as usize;
            let (cx1, cy1, cx2, cy2) = if is_lf {
                (bx1[cid], by1[cid], bx2[cid], by2[cid])
            } else {
                (self.x1[cid], self.y1[cid], self.x2[cid], self.y2[cid])
            };
            if cx1 < mx1 { mx1 = cx1; }
            if cy1 < my1 { my1 = cy1; }
            if cx2 > mx2 { mx2 = cx2; }
            if cy2 > my2 { my2 = cy2; }
        }
        self.x1[node] = mx1;
        self.y1[node] = my1;
        self.x2[node] = mx2;
        self.y2[node] = my2;
    }

    fn split_node(&mut self, node: usize, extra_child: usize, bx1: &[i64], by1: &[i64], bx2: &[i64], by2: &[i64]) -> usize {
        let is_lf = self.is_leaf[node];
        let off = node * 16;
        let mut tmp_c = [0usize; 17];
        let (mut tmp_x1, mut tmp_y1, mut tmp_x2, mut tmp_y2) = ([0i64; 17], [0i64; 17], [0i64; 17], [0i64; 17]);
        let mut used = [false; 17];
        for i in 0..16 {
            let cid = self.children[off + i] as usize;
            tmp_c[i] = cid;
            if is_lf == 1 {
                tmp_x1[i] = bx1[cid]; tmp_y1[i] = by1[cid]; tmp_x2[i] = bx2[cid]; tmp_y2[i] = by2[cid];
            } else {
                tmp_x1[i] = self.x1[cid]; tmp_y1[i] = self.y1[cid]; tmp_x2[i] = self.x2[cid]; tmp_y2[i] = self.y2[cid];
            }
        }
        tmp_c[16] = extra_child;
        if is_lf == 1 {
            tmp_x1[16] = bx1[extra_child]; tmp_y1[16] = by1[extra_child]; tmp_x2[16] = bx2[extra_child]; tmp_y2[16] = by2[extra_child];
        } else {
            tmp_x1[16] = self.x1[extra_child]; tmp_y1[16] = self.y1[extra_child]; tmp_x2[16] = self.x2[extra_child]; tmp_y2[16] = self.y2[extra_child];
        }

        let (mut s1, mut s2) = (0usize, 1usize);
        let mut worst_waste: i64 = -1_000_000_000_000;
        for i in 0..17 {
            let ai = rect_area(tmp_x1[i], tmp_y1[i], tmp_x2[i], tmp_y2[i]);
            for j in (i + 1)..17 {
                let ux1 = tmp_x1[i].min(tmp_x1[j]);
                let uy1 = tmp_y1[i].min(tmp_y1[j]);
                let ux2 = tmp_x2[i].max(tmp_x2[j]);
                let uy2 = tmp_y2[i].max(tmp_y2[j]);
                let aj = rect_area(tmp_x1[j], tmp_y1[j], tmp_x2[j], tmp_y2[j]);
                let waste = rect_area(ux1, uy1, ux2, uy2) - ai - aj;
                if waste > worst_waste {
                    worst_waste = waste;
                    s1 = i;
                    s2 = j;
                }
            }
        }

        let new_node = self.n_nodes;
        self.n_nodes += 1;
        self.is_leaf[new_node] = is_lf;
        self.parent[new_node] = self.parent[node];
        used[s1] = true;
        used[s2] = true;
        self.children[off] = tmp_c[s1] as i32;
        self.count[node] = 1;
        let (mut g1x1, mut g1y1, mut g1x2, mut g1y2) = (tmp_x1[s1], tmp_y1[s1], tmp_x2[s1], tmp_y2[s1]);
        let noff = new_node * 16;
        self.children[noff] = tmp_c[s2] as i32;
        self.count[new_node] = 1;
        let (mut g2x1, mut g2y1, mut g2x2, mut g2y2) = (tmp_x1[s2], tmp_y1[s2], tmp_x2[s2], tmp_y2[s2]);
        if is_lf == 0 {
            self.parent[tmp_c[s1]] = node as i32;
            self.parent[tmp_c[s2]] = new_node as i32;
        }

        let mut rem = 15usize;
        while rem > 0 {
            let (c1, c2) = (self.count[node], self.count[new_node]);
            if c1 + rem == 4 {
                for i in 0..17 {
                    if !used[i] {
                        let k = self.count[node];
                        self.children[off + k] = tmp_c[i] as i32;
                        if is_lf == 0 { self.parent[tmp_c[i]] = node as i32; }
                        self.count[node] += 1;
                    }
                }
                break;
            }
            if c2 + rem == 4 {
                for i in 0..17 {
                    if !used[i] {
                        let k = self.count[new_node];
                        self.children[noff + k] = tmp_c[i] as i32;
                        if is_lf == 0 { self.parent[tmp_c[i]] = new_node as i32; }
                        self.count[new_node] += 1;
                    }
                }
                break;
            }
            let (a1, a2) = (rect_area(g1x1, g1y1, g1x2, g1y2), rect_area(g2x1, g2y1, g2x2, g2y2));
            let (mut best_i, mut best_diff, mut best_grp) = (0usize, -1i64, 1);
            for i in 0..17 {
                if !used[i] {
                    let d1 = rect_area(g1x1.min(tmp_x1[i]), g1y1.min(tmp_y1[i]), g1x2.max(tmp_x2[i]), g1y2.max(tmp_y2[i])) - a1;
                    let d2 = rect_area(g2x1.min(tmp_x1[i]), g2y1.min(tmp_y1[i]), g2x2.max(tmp_x2[i]), g2y2.max(tmp_y2[i])) - a2;
                    let diff = (d1 - d2).abs();
                    if diff > best_diff {
                        best_diff = diff;
                        best_i = i;
                        best_grp = if d1 < d2 || (d1 == d2 && (a1 < a2 || (a1 == a2 && c1 <= c2))) { 1 } else { 2 };
                    }
                }
            }
            used[best_i] = true;
            rem -= 1;
            if best_grp == 1 {
                let k = self.count[node];
                self.children[off + k] = tmp_c[best_i] as i32;
                if is_lf == 0 { self.parent[tmp_c[best_i]] = node as i32; }
                self.count[node] += 1;
                g1x1 = g1x1.min(tmp_x1[best_i]); g1y1 = g1y1.min(tmp_y1[best_i]);
                g1x2 = g1x2.max(tmp_x2[best_i]); g1y2 = g1y2.max(tmp_y2[best_i]);
            } else {
                let k = self.count[new_node];
                self.children[noff + k] = tmp_c[best_i] as i32;
                if is_lf == 0 { self.parent[tmp_c[best_i]] = new_node as i32; }
                self.count[new_node] += 1;
                g2x1 = g2x1.min(tmp_x1[best_i]); g2y1 = g2y1.min(tmp_y1[best_i]);
                g2x2 = g2x2.max(tmp_x2[best_i]); g2y2 = g2y2.max(tmp_y2[best_i]);
            }
        }
        self.recompute_bbox(node, bx1, by1, bx2, by2);
        self.recompute_bbox(new_node, bx1, by1, bx2, by2);
        new_node
    }
}

#[inline]
fn rect_area(ax1: i64, ay1: i64, ax2: i64, ay2: i64) -> i64 {
    (ax2 - ax1) * (ay2 - ay1)
}

#[inline]
fn box_dist_sq(px: i64, py: i64, ax1: i64, ay1: i64, ax2: i64, ay2: i64) -> i64 {
    let dx = if px < ax1 { ax1 - px } else if px > ax2 { px - ax2 } else { 0 };
    let dy = if py < ay1 { ay1 - py } else if py > ay2 { py - ay2 } else { 0 };
    dx * dx + dy * dy
}

fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n_boxes = 10000usize;
    let (mut bx1, mut by1, mut bx2, mut by2) = (vec![0i64; n_boxes], vec![0i64; n_boxes], vec![0i64; n_boxes], vec![0i64; n_boxes]);
    let mut rng: i64 = 33445566;
    for i in 0..n_boxes {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let x = rng % 100000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let y = rng % 100000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let w = 10 + (rng % 400);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let h = 10 + (rng % 400);
        bx1[i] = x; by1[i] = y; bx2[i] = x + w; by2[i] = y + h;
    }

    let mut rt = RTree::new(4096);
    for bi in 0..n_boxes {
        let (rx1, ry1, rx2, ry2) = (bx1[bi], by1[bi], bx2[bi], by2[bi]);
        let mut cur = rt.root;
        while rt.is_leaf[cur] == 0 {
            let cnt = rt.count[cur];
            let off = cur * 16;
            let mut best_c = rt.children[off] as usize;
            let (mut best_enl, mut best_area) = (9_000_000_000_000_000i64, 9_000_000_000_000_000i64);
            for k in 0..cnt {
                let ch = rt.children[off + k] as usize;
                let ca = rect_area(rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch]);
                let enl = rect_area(rt.x1[ch].min(rx1), rt.y1[ch].min(ry1), rt.x2[ch].max(rx2), rt.y2[ch].max(ry2)) - ca;
                if enl < best_enl || (enl == best_enl && ca < best_area) {
                    best_enl = enl; best_area = ca; best_c = ch;
                }
            }
            cur = best_c;
        }
        let (mut ins_node, mut ins_item) = (cur, bi);
        loop {
            let cnt = rt.count[ins_node];
            if cnt < 16 {
                rt.children[ins_node * 16 + cnt] = ins_item as i32;
                if rt.is_leaf[ins_node] == 0 { rt.parent[ins_item] = ins_node as i32; }
                rt.count[ins_node] = cnt + 1;
                rt.recompute_bbox(ins_node, &bx1, &by1, &bx2, &by2);
                break;
            }
            let sib = rt.split_node(ins_node, ins_item, &bx1, &by1, &bx2, &by2);
            let par = rt.parent[ins_node];
            if par == -1 {
                let nr = rt.n_nodes;
                rt.n_nodes += 1;
                rt.is_leaf[nr] = 0; rt.count[nr] = 2; rt.parent[nr] = -1;
                rt.children[nr * 16] = ins_node as i32; rt.children[nr * 16 + 1] = sib as i32;
                rt.parent[ins_node] = nr as i32; rt.parent[sib] = nr as i32;
                rt.recompute_bbox(nr, &bx1, &by1, &bx2, &by2);
                rt.root = nr;
                break;
            }
            let par_u = par as usize;
            rt.recompute_bbox(par_u, &bx1, &by1, &bx2, &by2);
            ins_node = par_u;
            ins_item = sib;
        }
        let mut anc = rt.parent[cur];
        while anc != -1 {
            let au = anc as usize;
            rt.recompute_bbox(au, &bx1, &by1, &bx2, &by2);
            anc = rt.parent[au];
        }
    }

    let mut stk = vec![0usize; 2048];
    let (mut total_hits, mut ck) = (0i64, 0i64);
    for _ in 0..6000 {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let qx1 = rng % 99000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let qy1 = rng % 99000;
        let qx2 = qx1 + 1200 + ((rng >> 8) % 800);
        let qy2 = qy1 + 1200 + ((rng >> 12) % 800);
        let mut sp = 1usize;
        stk[0] = rt.root;
        let (mut hits, mut h) = (0i64, 0i64);
        while sp > 0 {
            sp -= 1;
            let nd = stk[sp];
            let cnt = rt.count[nd];
            let off = nd * 16;
            if rt.is_leaf[nd] == 1 {
                for k in 0..cnt {
                    let cid = rt.children[off + k] as usize;
                    if bx1[cid] <= qx2 && bx2[cid] >= qx1 && by1[cid] <= qy2 && by2[cid] >= qy1 {
                        hits += 1;
                        h = (h + cid as i64 + 1) % mod_v;
                    }
                }
            } else {
                for k in 0..cnt {
                    let ch = rt.children[off + k] as usize;
                    if rt.x1[ch] <= qx2 && rt.x2[ch] >= qx1 && rt.y1[ch] <= qy2 && rt.y2[ch] >= qy1 {
                        stk[sp] = ch;
                        sp += 1;
                    }
                }
            }
        }
        total_hits += hits;
        ck = (ck * 31 + hits * 13 + h) % mod_v;
    }

    let mut pq_d = vec![0i64; 4096];
    let mut pq_id = vec![0usize; 4096];
    let mut pq_leaf = vec![0i32; 4096];
    for _ in 0..3000 {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let px = rng % 100000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let py = rng % 100000;
        let (mut hsz, mut found_k) = (1usize, 0);
        pq_d[0] = box_dist_sq(px, py, rt.x1[rt.root], rt.y1[rt.root], rt.x2[rt.root], rt.y2[rt.root]);
        pq_id[0] = rt.root;
        pq_leaf[0] = 0;
        while hsz > 0 && found_k < 4 {
            let (cd, cid, citem) = (pq_d[0], pq_id[0], pq_leaf[0]);
            hsz -= 1;
            if hsz > 0 {
                pq_d[0] = pq_d[hsz]; pq_id[0] = pq_id[hsz]; pq_leaf[0] = pq_leaf[hsz];
                let mut p = 0;
                loop {
                    let lch = p * 2 + 1;
                    if lch >= hsz { break; }
                    let mut sm = lch;
                    let rch = lch + 1;
                    if rch < hsz && (pq_d[rch] < pq_d[lch] || (pq_d[rch] == pq_d[lch] && (pq_leaf[rch] > pq_leaf[lch] || (pq_leaf[rch] == pq_leaf[lch] && pq_id[rch] < pq_id[lch])))) {
                        sm = rch;
                    }
                    if pq_d[p] < pq_d[sm] || (pq_d[p] == pq_d[sm] && (pq_leaf[p] > pq_leaf[sm] || (pq_leaf[p] == pq_leaf[sm] && pq_id[p] <= pq_id[sm]))) {
                        break;
                    }
                    pq_d.swap(p, sm); pq_id.swap(p, sm); pq_leaf.swap(p, sm);
                    p = sm;
                }
            }
            if citem == 1 {
                found_k += 1;
                total_hits += 1;
                ck = (ck * 31 + cid as i64 + (cd & 65535)) % mod_v;
            } else {
                let (cnt, off, is_lf) = (rt.count[cid], cid * 16, rt.is_leaf[cid]);
                for k in 0..cnt {
                    let ch = rt.children[off + k] as usize;
                    let nd = if is_lf == 1 {
                        box_dist_sq(px, py, bx1[ch], by1[ch], bx2[ch], by2[ch])
                    } else {
                        box_dist_sq(px, py, rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch])
                    };
                    let mut cp = hsz;
                    pq_d[cp] = nd; pq_id[cp] = ch; pq_leaf[cp] = is_lf;
                    hsz += 1;
                    while cp > 0 {
                        let par = (cp - 1) / 2;
                        if pq_d[par] < pq_d[cp] || (pq_d[par] == pq_d[cp] && (pq_leaf[par] > pq_leaf[cp] || (pq_leaf[par] == pq_leaf[cp] && pq_id[par] <= pq_id[cp]))) {
                            break;
                        }
                        pq_d.swap(par, cp); pq_id.swap(par, cp); pq_leaf.swap(par, cp);
                        cp = par;
                    }
                }
            }
        }
    }
    println!("{total_hits}\n{ck}");
}
