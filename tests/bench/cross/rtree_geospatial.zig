const std = @import("std");

const RTree = struct {
    is_leaf: []i32,
    count: []i32,
    parent: []i32,
    x1: []i64,
    y1: []i64,
    x2: []i64,
    y2: []i64,
    children: []i32,
    n_nodes: usize,
    root: usize,
};

inline fn rectArea(ax1: i64, ay1: i64, ax2: i64, ay2: i64) i64 {
    return (ax2 - ax1) * (ay2 - ay1);
}

fn recomputeBbox(rt: *RTree, node: usize, bx1: []const i64, by1: []const i64, bx2: []const i64, by2: []const i64) void {
    const cnt: usize = @intCast(rt.count[node]);
    if (cnt == 0) return;
    const off = node * 16;
    const is_lf = rt.is_leaf[node] != 0;
    var mx1: i64 = 2000000000;
    var my1: i64 = 2000000000;
    var mx2: i64 = -2000000000;
    var my2: i64 = -2000000000;
    var i: usize = 0;
    while (i < cnt) : (i += 1) {
        const cid: usize = @intCast(rt.children[off + i]);
        var cx1: i64 = undefined;
        var cy1: i64 = undefined;
        var cx2: i64 = undefined;
        var cy2: i64 = undefined;
        if (is_lf) {
            cx1 = bx1[cid];
            cy1 = by1[cid];
            cx2 = bx2[cid];
            cy2 = by2[cid];
        } else {
            cx1 = rt.x1[cid];
            cy1 = rt.y1[cid];
            cx2 = rt.x2[cid];
            cy2 = rt.y2[cid];
        }
        if (cx1 < mx1) mx1 = cx1;
        if (cy1 < my1) my1 = cy1;
        if (cx2 > mx2) mx2 = cx2;
        if (cy2 > my2) my2 = cy2;
    }
    rt.x1[node] = mx1;
    rt.y1[node] = my1;
    rt.x2[node] = mx2;
    rt.y2[node] = my2;
}

fn splitNode(rt: *RTree, node: usize, extra_child: i32, bx1: []const i64, by1: []const i64, bx2: []const i64, by2: []const i64) usize {
    const is_lf = rt.is_leaf[node] != 0;
    const off = node * 16;
    var tmp_c: [17]i32 = undefined;
    var tmp_x1: [17]i64 = undefined;
    var tmp_y1: [17]i64 = undefined;
    var tmp_x2: [17]i64 = undefined;
    var tmp_y2: [17]i64 = undefined;
    var used: [17]bool = @splat(false);

    var i: usize = 0;
    while (i < 16) : (i += 1) {
        const cid_i32 = rt.children[off + i];
        const cid: usize = @intCast(cid_i32);
        tmp_c[i] = cid_i32;
        if (is_lf) {
            tmp_x1[i] = bx1[cid];
            tmp_y1[i] = by1[cid];
            tmp_x2[i] = bx2[cid];
            tmp_y2[i] = by2[cid];
        } else {
            tmp_x1[i] = rt.x1[cid];
            tmp_y1[i] = rt.y1[cid];
            tmp_x2[i] = rt.x2[cid];
            tmp_y2[i] = rt.y2[cid];
        }
    }
    tmp_c[16] = extra_child;
    const ec_u: usize = @intCast(extra_child);
    if (is_lf) {
        tmp_x1[16] = bx1[ec_u];
        tmp_y1[16] = by1[ec_u];
        tmp_x2[16] = bx2[ec_u];
        tmp_y2[16] = by2[ec_u];
    } else {
        tmp_x1[16] = rt.x1[ec_u];
        tmp_y1[16] = rt.y1[ec_u];
        tmp_x2[16] = rt.x2[ec_u];
        tmp_y2[16] = rt.y2[ec_u];
    }

    var s1: usize = 0;
    var s2: usize = 1;
    var worst_waste: i64 = -1000000000000;
    i = 0;
    while (i < 17) : (i += 1) {
        const ai = rectArea(tmp_x1[i], tmp_y1[i], tmp_x2[i], tmp_y2[i]);
        var j: usize = i + 1;
        while (j < 17) : (j += 1) {
            const ux1 = @min(tmp_x1[i], tmp_x1[j]);
            const uy1 = @min(tmp_y1[i], tmp_y1[j]);
            const ux2 = @max(tmp_x2[i], tmp_x2[j]);
            const uy2 = @max(tmp_y2[i], tmp_y2[j]);
            const aj = rectArea(tmp_x1[j], tmp_y1[j], tmp_x2[j], tmp_y2[j]);
            const waste = rectArea(ux1, uy1, ux2, uy2) - ai - aj;
            if (waste > worst_waste) {
                worst_waste = waste;
                s1 = i;
                s2 = j;
            }
        }
    }

    const new_node = rt.n_nodes;
    rt.n_nodes += 1;
    rt.is_leaf[new_node] = rt.is_leaf[node];
    rt.parent[new_node] = rt.parent[node];
    used[s1] = true;
    used[s2] = true;
    rt.children[off] = tmp_c[s1];
    rt.count[node] = 1;
    var g1x1 = tmp_x1[s1];
    var g1y1 = tmp_y1[s1];
    var g1x2 = tmp_x2[s1];
    var g1y2 = tmp_y2[s1];
    const noff = new_node * 16;
    rt.children[noff] = tmp_c[s2];
    rt.count[new_node] = 1;
    var g2x1 = tmp_x1[s2];
    var g2y1 = tmp_y1[s2];
    var g2x2 = tmp_x2[s2];
    var g2y2 = tmp_y2[s2];
    if (!is_lf) {
        rt.parent[@intCast(tmp_c[s1])] = @intCast(node);
        rt.parent[@intCast(tmp_c[s2])] = @intCast(new_node);
    }

    var rem: i32 = 15;
    while (rem > 0) {
        const c1 = rt.count[node];
        const c2 = rt.count[new_node];
        if (c1 + rem == 4) {
            i = 0;
            while (i < 17) : (i += 1) {
                if (!used[i]) {
                    const idx: usize = @intCast(rt.count[node]);
                    rt.count[node] += 1;
                    rt.children[off + idx] = tmp_c[i];
                    if (!is_lf) rt.parent[@intCast(tmp_c[i])] = @intCast(node);
                    used[i] = true;
                }
            }
            break;
        }
        if (c2 + rem == 4) {
            i = 0;
            while (i < 17) : (i += 1) {
                if (!used[i]) {
                    const idx: usize = @intCast(rt.count[new_node]);
                    rt.count[new_node] += 1;
                    rt.children[noff + idx] = tmp_c[i];
                    if (!is_lf) rt.parent[@intCast(tmp_c[i])] = @intCast(new_node);
                    used[i] = true;
                }
            }
            break;
        }
        const a1 = rectArea(g1x1, g1y1, g1x2, g1y2);
        const a2 = rectArea(g2x1, g2y1, g2x2, g2y2);
        var best_i: usize = 0;
        var best_grp: i32 = 1;
        var best_diff: i64 = -1;
        i = 0;
        while (i < 17) : (i += 1) {
            if (!used[i]) {
                const nx1 = @min(tmp_x1[i], g1x1);
                const ny1 = @min(tmp_y1[i], g1y1);
                const nx2 = @max(tmp_x2[i], g1x2);
                const ny2 = @max(tmp_y2[i], g1y2);
                const d1 = rectArea(nx1, ny1, nx2, ny2) - a1;
                const mx1 = @min(tmp_x1[i], g2x1);
                const my1 = @min(tmp_y1[i], g2y1);
                const mx2 = @max(tmp_x2[i], g2x2);
                const my2 = @max(tmp_y2[i], g2y2);
                const d2 = rectArea(mx1, my1, mx2, my2) - a2;
                const diff = if (d1 >= d2) d1 - d2 else d2 - d1;
                if (diff > best_diff) {
                    best_diff = diff;
                    best_i = i;
                    best_grp = if (d1 < d2 or (d1 == d2 and (a1 < a2 or (a1 == a2 and c1 <= c2)))) 1 else 2;
                }
            }
        }
        used[best_i] = true;
        rem -= 1;
        if (best_grp == 1) {
            const idx: usize = @intCast(rt.count[node]);
            rt.count[node] += 1;
            rt.children[off + idx] = tmp_c[best_i];
            if (!is_lf) rt.parent[@intCast(tmp_c[best_i])] = @intCast(node);
            if (tmp_x1[best_i] < g1x1) g1x1 = tmp_x1[best_i];
            if (tmp_y1[best_i] < g1y1) g1y1 = tmp_y1[best_i];
            if (tmp_x2[best_i] > g1x2) g1x2 = tmp_x2[best_i];
            if (tmp_y2[best_i] > g1y2) g1y2 = tmp_y2[best_i];
        } else {
            const idx: usize = @intCast(rt.count[new_node]);
            rt.count[new_node] += 1;
            rt.children[noff + idx] = tmp_c[best_i];
            if (!is_lf) rt.parent[@intCast(tmp_c[best_i])] = @intCast(new_node);
            if (tmp_x1[best_i] < g2x1) g2x1 = tmp_x1[best_i];
            if (tmp_y1[best_i] < g2y1) g2y1 = tmp_y1[best_i];
            if (tmp_x2[best_i] > g2x2) g2x2 = tmp_x2[best_i];
            if (tmp_y2[best_i] > g2y2) g2y2 = tmp_y2[best_i];
        }
    }
    recomputeBbox(rt, node, bx1, by1, bx2, by2);
    recomputeBbox(rt, new_node, bx1, by1, bx2, by2);
    return new_node;
}

inline fn boxDistSq(px: i64, py: i64, ax1: i64, ay1: i64, ax2: i64, ay2: i64) i64 {
    const dx: i64 = if (px < ax1) ax1 - px else if (px > ax2) px - ax2 else 0;
    const dy: i64 = if (py < ay1) ay1 - py else if (py > ay2) py - ay2 else 0;
    return dx * dx + dy * dy;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1000000007;
    const n_boxes: usize = 10000;
    const max_nodes: usize = 4096;

    const bx1 = try alloc.alloc(i64, n_boxes);
    defer alloc.free(bx1);
    const by1 = try alloc.alloc(i64, n_boxes);
    defer alloc.free(by1);
    const bx2 = try alloc.alloc(i64, n_boxes);
    defer alloc.free(bx2);
    const by2 = try alloc.alloc(i64, n_boxes);
    defer alloc.free(by2);

    var rt = RTree{
        .is_leaf = try alloc.alloc(i32, max_nodes),
        .count = try alloc.alloc(i32, max_nodes),
        .parent = try alloc.alloc(i32, max_nodes),
        .x1 = try alloc.alloc(i64, max_nodes),
        .y1 = try alloc.alloc(i64, max_nodes),
        .x2 = try alloc.alloc(i64, max_nodes),
        .y2 = try alloc.alloc(i64, max_nodes),
        .children = try alloc.alloc(i32, max_nodes * 16),
        .n_nodes = 1,
        .root = 0,
    };
    defer alloc.free(rt.is_leaf);
    defer alloc.free(rt.count);
    defer alloc.free(rt.parent);
    defer alloc.free(rt.x1);
    defer alloc.free(rt.y1);
    defer alloc.free(rt.x2);
    defer alloc.free(rt.y2);
    defer alloc.free(rt.children);

    @memset(rt.is_leaf, 0);
    @memset(rt.count, 0);
    @memset(rt.parent, -1);
    @memset(rt.x1, 0);
    @memset(rt.y1, 0);
    @memset(rt.x2, 0);
    @memset(rt.y2, 0);
    @memset(rt.children, -1);
    rt.is_leaf[0] = 1;

    var rng: i64 = 33445566;
    var i: usize = 0;
    while (i < n_boxes) : (i += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const x = @rem(rng, 100000);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const y = @rem(rng, 100000);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const w = 10 + @rem(rng, 400);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const h = 10 + @rem(rng, 400);
        bx1[i] = x;
        by1[i] = y;
        bx2[i] = x + w;
        by2[i] = y + h;
    }

    var bi: usize = 0;
    while (bi < n_boxes) : (bi += 1) {
        const rx1 = bx1[bi];
        const ry1 = by1[bi];
        const rx2 = bx2[bi];
        const ry2 = by2[bi];
        var cur = rt.root;
        while (rt.is_leaf[cur] == 0) {
            const cnt: usize = @intCast(rt.count[cur]);
            const off = cur * 16;
            var best_c: usize = @intCast(rt.children[off]);
            var best_enl: i64 = 9000000000000000;
            var best_area: i64 = 9000000000000000;
            var k: usize = 0;
            while (k < cnt) : (k += 1) {
                const ch: usize = @intCast(rt.children[off + k]);
                const ca = rectArea(rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch]);
                const ux1 = @min(rx1, rt.x1[ch]);
                const uy1 = @min(ry1, rt.y1[ch]);
                const ux2 = @max(rx2, rt.x2[ch]);
                const uy2 = @max(ry2, rt.y2[ch]);
                const enl = rectArea(ux1, uy1, ux2, uy2) - ca;
                if (enl < best_enl or (enl == best_enl and ca < best_area)) {
                    best_enl = enl;
                    best_area = ca;
                    best_c = ch;
                }
            }
            cur = best_c;
        }
        var ins_node = cur;
        var ins_item: i32 = @intCast(bi);
        while (true) {
            const cnt = rt.count[ins_node];
            if (cnt < 16) {
                const cnt_u: usize = @intCast(cnt);
                rt.children[ins_node * 16 + cnt_u] = ins_item;
                if (rt.is_leaf[ins_node] == 0) rt.parent[@intCast(ins_item)] = @intCast(ins_node);
                rt.count[ins_node] = cnt + 1;
                recomputeBbox(&rt, ins_node, bx1, by1, bx2, by2);
                break;
            }
            const sib = splitNode(&rt, ins_node, ins_item, bx1, by1, bx2, by2);
            const par = rt.parent[ins_node];
            if (par == -1) {
                const nr = rt.n_nodes;
                rt.n_nodes += 1;
                rt.is_leaf[nr] = 0;
                rt.count[nr] = 2;
                rt.parent[nr] = -1;
                rt.children[nr * 16] = @intCast(ins_node);
                rt.children[nr * 16 + 1] = @intCast(sib);
                rt.parent[ins_node] = @intCast(nr);
                rt.parent[sib] = @intCast(nr);
                recomputeBbox(&rt, nr, bx1, by1, bx2, by2);
                rt.root = nr;
                break;
            }
            const par_u: usize = @intCast(par);
            recomputeBbox(&rt, par_u, bx1, by1, bx2, by2);
            ins_node = par_u;
            ins_item = @intCast(sib);
        }
        var anc = rt.parent[cur];
        while (anc != -1) {
            const anc_u: usize = @intCast(anc);
            recomputeBbox(&rt, anc_u, bx1, by1, bx2, by2);
            anc = rt.parent[anc_u];
        }
    }

    const stk = try alloc.alloc(usize, 2048);
    defer alloc.free(stk);
    var total_hits: i64 = 0;
    var ck: i64 = 0;
    var qi: usize = 0;
    while (qi < 6000) : (qi += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const qx1 = @rem(rng, 99000);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const qy1 = @rem(rng, 99000);
        const qx2 = qx1 + 1200 + @rem(rng >> 8, 800);
        const qy2 = qy1 + 1200 + @rem(rng >> 12, 800);
        var sp: usize = 1;
        stk[0] = rt.root;
        var hits: i64 = 0;
        var h: i64 = 0;
        while (sp > 0) {
            sp -= 1;
            const nd = stk[sp];
            const cnt: usize = @intCast(rt.count[nd]);
            const off = nd * 16;
            if (rt.is_leaf[nd] != 0) {
                var k: usize = 0;
                while (k < cnt) : (k += 1) {
                    const cid: usize = @intCast(rt.children[off + k]);
                    if (bx1[cid] <= qx2 and bx2[cid] >= qx1 and by1[cid] <= qy2 and by2[cid] >= qy1) {
                        hits += 1;
                        h = @rem(h + @as(i64, @intCast(cid)) + 1, mod_v);
                    }
                }
            } else {
                var k: usize = 0;
                while (k < cnt) : (k += 1) {
                    const ch: usize = @intCast(rt.children[off + k]);
                    if (rt.x1[ch] <= qx2 and rt.x2[ch] >= qx1 and rt.y1[ch] <= qy2 and rt.y2[ch] >= qy1) {
                        stk[sp] = ch;
                        sp += 1;
                    }
                }
            }
        }
        total_hits += hits;
        ck = @rem(ck * 31 + hits * 13 + h, mod_v);
    }

    const pq_d = try alloc.alloc(i64, 4096);
    defer alloc.free(pq_d);
    const pq_id = try alloc.alloc(usize, 4096);
    defer alloc.free(pq_id);
    const pq_leaf = try alloc.alloc(i32, 4096);
    defer alloc.free(pq_leaf);

    qi = 0;
    while (qi < 3000) : (qi += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const px = @rem(rng, 100000);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const py = @rem(rng, 100000);
        var hsz: usize = 1;
        var found_k: usize = 0;
        pq_d[0] = boxDistSq(px, py, rt.x1[rt.root], rt.y1[rt.root], rt.x2[rt.root], rt.y2[rt.root]);
        pq_id[0] = rt.root;
        pq_leaf[0] = 0;
        while (hsz > 0 and found_k < 4) {
            const cd = pq_d[0];
            const cid = pq_id[0];
            const citem = pq_leaf[0];
            hsz -= 1;
            if (hsz > 0) {
                pq_d[0] = pq_d[hsz];
                pq_id[0] = pq_id[hsz];
                pq_leaf[0] = pq_leaf[hsz];
                var p: usize = 0;
                while (true) {
                    const lch = p * 2 + 1;
                    if (lch >= hsz) break;
                    var sm = lch;
                    const rch = lch + 1;
                    if (rch < hsz and (pq_d[rch] < pq_d[lch] or (pq_d[rch] == pq_d[lch] and (pq_leaf[rch] > pq_leaf[lch] or (pq_leaf[rch] == pq_leaf[lch] and pq_id[rch] < pq_id[lch]))))) {
                        sm = rch;
                    }
                    if (pq_d[p] < pq_d[sm] or (pq_d[p] == pq_d[sm] and (pq_leaf[p] > pq_leaf[sm] or (pq_leaf[p] == pq_leaf[sm] and pq_id[p] <= pq_id[sm])))) break;
                    const td = pq_d[p];
                    const ti = pq_id[p];
                    const tl = pq_leaf[p];
                    pq_d[p] = pq_d[sm];
                    pq_id[p] = pq_id[sm];
                    pq_leaf[p] = pq_leaf[sm];
                    pq_d[sm] = td;
                    pq_id[sm] = ti;
                    pq_leaf[sm] = tl;
                    p = sm;
                }
            }
            if (citem != 0) {
                found_k += 1;
                total_hits += 1;
                ck = @rem(ck * 31 + @as(i64, @intCast(cid)) + (cd & 65535), mod_v);
            } else {
                const cnt: usize = @intCast(rt.count[cid]);
                const off = cid * 16;
                const is_lf = rt.is_leaf[cid];
                var k: usize = 0;
                while (k < cnt) : (k += 1) {
                    const ch: usize = @intCast(rt.children[off + k]);
                    const nd = if (is_lf != 0)
                        boxDistSq(px, py, bx1[ch], by1[ch], bx2[ch], by2[ch])
                    else
                        boxDistSq(px, py, rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch]);
                    var cp = hsz;
                    hsz += 1;
                    pq_d[cp] = nd;
                    pq_id[cp] = ch;
                    pq_leaf[cp] = is_lf;
                    while (cp > 0) {
                        const par = (cp - 1) / 2;
                        if (pq_d[par] < pq_d[cp] or (pq_d[par] == pq_d[cp] and (pq_leaf[par] > pq_leaf[cp] or (pq_leaf[par] == pq_leaf[cp] and pq_id[par] <= pq_id[cp])))) break;
                        const td = pq_d[par];
                        const ti = pq_id[par];
                        const tl = pq_leaf[par];
                        pq_d[par] = pq_d[cp];
                        pq_id[par] = pq_id[cp];
                        pq_leaf[par] = pq_leaf[cp];
                        pq_d[cp] = td;
                        pq_id[cp] = ti;
                        pq_leaf[cp] = tl;
                        cp = par;
                    }
                }
            }
        }
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_hits, ck });
    try writer.interface.flush();
}
