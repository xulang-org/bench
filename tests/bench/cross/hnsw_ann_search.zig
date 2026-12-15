const std = @import("std");

fn l2Sq(vecs: []const i64, dim: usize, a: usize, b: usize) i64 {
    var s: i64 = 0;
    const va = vecs[a * dim .. a * dim + dim];
    const vb = vecs[b * dim .. b * dim + dim];
    for (0..dim) |k| {
        const d = va[k] - vb[k];
        s += d * d;
    }
    return s;
}

fn l2SqQ(vecs: []const i64, q: []const i64, q_off: usize, dim: usize, a: usize) i64 {
    var s: i64 = 0;
    const va = vecs[a * dim .. a * dim + dim];
    const vq = q[q_off .. q_off + dim];
    for (0..dim) |k| {
        const d = va[k] - vq[k];
        s += d * d;
    }
    return s;
}

fn searchLayer(
    vecs: []const i64,
    dim: usize,
    q: []const i64,
    q_off: usize,
    is_vec_q: bool,
    q_node: usize,
    entry: usize,
    lvl: usize,
    ef: usize,
    adj_deg: []const i64,
    adj_list: []const i64,
    m0: usize,
    m_max: usize,
    vis: []i64,
    vis_gen: i64,
    cand_id: []usize,
    cand_dist: []i64,
    res_id: []usize,
    res_dist: []i64,
    hops_out: *i64,
) usize {
    const d0 = if (is_vec_q) l2SqQ(vecs, q, q_off, dim, entry) else l2Sq(vecs, dim, entry, q_node);
    vis[entry] = vis_gen;
    var cand_n: usize = 1;
    cand_id[0] = entry;
    cand_dist[0] = d0;
    var res_n: usize = 1;
    res_id[0] = entry;
    res_dist[0] = d0;
    var hops: i64 = 0;

    while (cand_n > 0) {
        const cur_id = cand_id[0];
        const cur_d = cand_dist[0];
        cand_n -= 1;
        if (cand_n > 0) {
            cand_id[0] = cand_id[cand_n];
            cand_dist[0] = cand_dist[cand_n];
            var p: usize = 0;
            while (true) {
                const lch = p * 2 + 1;
                if (lch >= cand_n) break;
                var sm = lch;
                const rch = lch + 1;
                if (rch < cand_n) {
                    if (cand_dist[rch] < cand_dist[lch] or (cand_dist[rch] == cand_dist[lch] and cand_id[rch] < cand_id[lch])) {
                        sm = rch;
                    }
                }
                if (cand_dist[p] < cand_dist[sm] or (cand_dist[p] == cand_dist[sm] and cand_id[p] <= cand_id[sm])) break;
                const ti = cand_id[p];
                cand_id[p] = cand_id[sm];
                cand_id[sm] = ti;
                const td = cand_dist[p];
                cand_dist[p] = cand_dist[sm];
                cand_dist[sm] = td;
                p = sm;
            }
        }

        var worst_d = res_dist[res_n - 1];
        var worst_id = res_id[res_n - 1];
        if (res_n >= ef and (cur_d > worst_d or (cur_d == worst_d and cur_id > worst_id))) break;

        const slot_off = if (lvl == 0) (cur_id * m0) else (2048 * m0 + ((lvl - 1) * 2048 + cur_id) * m_max);
        const deg: usize = @intCast(adj_deg[lvl * 2048 + cur_id]);
        for (0..deg) |k| {
            const nb: usize = @intCast(adj_list[slot_off + k]);
            if (vis[nb] != vis_gen) {
                vis[nb] = vis_gen;
                hops += 1;
                const nd = if (is_vec_q) l2SqQ(vecs, q, q_off, dim, nb) else l2Sq(vecs, dim, nb, q_node);
                worst_d = res_dist[res_n - 1];
                worst_id = res_id[res_n - 1];
                if (res_n < ef or nd < worst_d or (nd == worst_d and nb < worst_id)) {
                    var cp = cand_n;
                    cand_id[cp] = nb;
                    cand_dist[cp] = nd;
                    cand_n += 1;
                    while (cp > 0) {
                        const par = (cp - 1) / 2;
                        if (cand_dist[par] < cand_dist[cp] or (cand_dist[par] == cand_dist[cp] and cand_id[par] <= cand_id[cp])) break;
                        const ti = cand_id[par];
                        cand_id[par] = cand_id[cp];
                        cand_id[cp] = ti;
                        const td = cand_dist[par];
                        cand_dist[par] = cand_dist[cp];
                        cand_dist[cp] = td;
                        cp = par;
                    }
                    var pos = res_n;
                    if (res_n < ef) {
                        res_n += 1;
                    } else {
                        pos = res_n - 1;
                    }
                    while (pos > 0) {
                        const pd = res_dist[pos - 1];
                        const pi = res_id[pos - 1];
                        if (nd < pd or (nd == pd and nb < pi)) {
                            res_dist[pos] = pd;
                            res_id[pos] = pi;
                            pos -= 1;
                        } else {
                            break;
                        }
                    }
                    res_dist[pos] = nd;
                    res_id[pos] = nb;
                }
            }
        }
    }
    hops_out.* += hops;
    return res_n;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1000000007;
    const n_nodes: usize = 2048;
    const dim: usize = 16;
    const m_max: usize = 8;
    const m0: usize = 16;
    const ef_const: usize = 16;
    const ef_search: usize = 24;
    const n_levels: usize = 4;
    const n_queries: usize = 1600;
    var rng: i64 = 31415926;

    const vecs = try alloc.alloc(i64, n_nodes * dim);
    defer alloc.free(vecs);
    for (0..n_nodes * dim) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        vecs[i] = (rng & 255) - 128;
    }

    const node_lvl = try alloc.alloc(usize, n_nodes);
    defer alloc.free(node_lvl);
    for (0..n_nodes) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const r = (rng >> 8) & 63;
        node_lvl[i] = if (r == 0) 3 else if (r <= 3) 2 else if (r <= 15) 1 else 0;
    }

    const adj_deg = try alloc.alloc(i64, n_levels * n_nodes);
    defer alloc.free(adj_deg);
    @memset(adj_deg, 0);

    const adj_list = try alloc.alloc(i64, n_nodes * m0 + 3 * n_nodes * m_max);
    defer alloc.free(adj_list);
    @memset(adj_list, 0);

    const vis = try alloc.alloc(i64, n_nodes);
    defer alloc.free(vis);
    @memset(vis, 0);
    var vis_gen: i64 = 0;

    const cand_id = try alloc.alloc(usize, n_nodes);
    defer alloc.free(cand_id);
    const cand_dist = try alloc.alloc(i64, n_nodes);
    defer alloc.free(cand_dist);
    const res_id = try alloc.alloc(usize, n_nodes);
    defer alloc.free(res_id);
    const res_dist = try alloc.alloc(i64, n_nodes);
    defer alloc.free(res_dist);
    const dummy_q: [16]i64 = @splat(0);

    var entry: usize = 0;
    var max_lvl: usize = node_lvl[0];
    var total_hops: i64 = 0;

    for (1..n_nodes) |u| {
        const ulvl = node_lvl[u];
        var cur = entry;
        var cur_d = l2Sq(vecs, dim, cur, u);
        var lv = max_lvl;
        while (lv > ulvl) : (lv -= 1) {
            var changed = true;
            while (changed) {
                changed = false;
                const slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                const deg: usize = @intCast(adj_deg[lv * n_nodes + cur]);
                for (0..deg) |k| {
                    const nb: usize = @intCast(adj_list[slot_off + k]);
                    total_hops += 1;
                    const nd = l2Sq(vecs, dim, nb, u);
                    if (nd < cur_d or (nd == cur_d and nb < cur)) {
                        cur_d = nd;
                        cur = nb;
                        changed = true;
                    }
                }
            }
        }
        const top_l = if (ulvl < max_lvl) ulvl else max_lvl;
        var lv_cnt = top_l + 1;
        while (lv_cnt > 0) {
            lv_cnt -= 1;
            const lv_cur = lv_cnt;
            vis_gen += 1;
            const res_n = searchLayer(
                vecs,
                dim,
                &dummy_q,
                0,
                false,
                u,
                cur,
                lv_cur,
                ef_const,
                adj_deg,
                adj_list,
                m0,
                m_max,
                vis,
                vis_gen,
                cand_id,
                cand_dist,
                res_id,
                res_dist,
                &total_hops,
            );
            const m_lim = if (lv_cur == 0) m0 else m_max;
            const take = if (res_n < m_lim) res_n else m_lim;
            const u_off = if (lv_cur == 0) (u * m0) else (n_nodes * m0 + ((lv_cur - 1) * n_nodes + u) * m_max);
            for (0..take) |k| {
                const nb = res_id[k];
                adj_list[u_off + k] = @intCast(nb);
                adj_deg[lv_cur * n_nodes + u] = @intCast(k + 1);
                const nb_off = if (lv_cur == 0) (nb * m0) else (n_nodes * m0 + ((lv_cur - 1) * n_nodes + nb) * m_max);
                const nb_deg: usize = @intCast(adj_deg[lv_cur * n_nodes + nb]);
                if (nb_deg < m_lim) {
                    adj_list[nb_off + nb_deg] = @intCast(u);
                    adj_deg[lv_cur * n_nodes + nb] = @intCast(nb_deg + 1);
                } else {
                    const du = l2Sq(vecs, dim, nb, u);
                    var worst_idx: isize = -1;
                    var worst_val = du;
                    for (0..nb_deg) |j| {
                        const dj = l2Sq(vecs, dim, nb, @intCast(adj_list[nb_off + j]));
                        if (dj > worst_val) {
                            worst_val = dj;
                            worst_idx = @intCast(j);
                        }
                    }
                    if (worst_idx >= 0) {
                        adj_list[nb_off + @as(usize, @intCast(worst_idx))] = @intCast(u);
                    }
                }
            }
            if (res_n > 0) cur = res_id[0];
        }
        if (ulvl > max_lvl) {
            max_lvl = ulvl;
            entry = u;
        }
    }

    const queries = try alloc.alloc(i64, n_queries * dim);
    defer alloc.free(queries);
    for (0..n_queries * dim) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        queries[i] = (rng & 255) - 128;
    }

    var ck: i64 = 0;
    for (0..n_queries) |qi| {
        const q_off = qi * dim;
        var cur = entry;
        var cur_d = l2SqQ(vecs, queries, q_off, dim, cur);
        var lv = max_lvl;
        while (lv > 0) : (lv -= 1) {
            var changed = true;
            while (changed) {
                changed = false;
                const slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                const deg: usize = @intCast(adj_deg[lv * n_nodes + cur]);
                for (0..deg) |k| {
                    const nb: usize = @intCast(adj_list[slot_off + k]);
                    total_hops += 1;
                    const nd = l2SqQ(vecs, queries, q_off, dim, nb);
                    if (nd < cur_d or (nd == cur_d and nb < cur)) {
                        cur_d = nd;
                        cur = nb;
                        changed = true;
                    }
                }
            }
        }
        vis_gen += 1;
        const res_n = searchLayer(
            vecs,
            dim,
            queries,
            q_off,
            true,
            0,
            cur,
            0,
            ef_search,
            adj_deg,
            adj_list,
            m0,
            m_max,
            vis,
            vis_gen,
            cand_id,
            cand_dist,
            res_id,
            res_dist,
            &total_hops,
        );
        const top_k = if (res_n < 8) res_n else 8;
        var h: i64 = 0;
        for (0..top_k) |k| {
            h = @rem(h * 131 + @as(i64, @intCast(res_id[k])) * 17 + (res_dist[k] & 65535), mod_v);
        }
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_hops, ck });
    try writer.interface.flush();
}
