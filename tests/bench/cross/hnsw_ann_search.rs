fn l2_sq(vecs: &[i64], dim: usize, a: usize, b: usize) -> i64 {
    let mut s: i64 = 0;
    let oa = a * dim;
    let ob = b * dim;
    for k in 0..dim {
        let d = vecs[oa + k] - vecs[ob + k];
        s += d * d;
    }
    s
}

fn l2_sq_q(vecs: &[i64], q: &[i64], q_off: usize, dim: usize, a: usize) -> i64 {
    let mut s: i64 = 0;
    let oa = a * dim;
    for k in 0..dim {
        let d = vecs[oa + k] - q[q_off + k];
        s += d * d;
    }
    s
}

fn search_layer(
    vecs: &[i64], dim: usize, q: &[i64], q_off: usize, is_vec_q: bool, q_node: usize,
    entry: usize, lvl: usize, ef: usize, adj_deg: &[i64], adj_list: &[i64],
    m0: usize, m_max: usize, vis: &mut [i64], vis_gen: i64,
    cand_id: &mut [usize], cand_dist: &mut [i64], res_id: &mut [usize], res_dist: &mut [i64],
) -> (usize, i64) {
    let d0 = if is_vec_q { l2_sq_q(vecs, q, q_off, dim, entry) } else { l2_sq(vecs, dim, entry, q_node) };
    vis[entry] = vis_gen;
    let mut cand_n = 1usize;
    cand_id[0] = entry;
    cand_dist[0] = d0;
    let mut res_n = 1usize;
    res_id[0] = entry;
    res_dist[0] = d0;
    let mut hops: i64 = 0;

    while cand_n > 0 {
        let cur_id = cand_id[0];
        let cur_d = cand_dist[0];
        cand_n -= 1;
        if cand_n > 0 {
            cand_id[0] = cand_id[cand_n];
            cand_dist[0] = cand_dist[cand_n];
            let mut p = 0usize;
            loop {
                let lch = p * 2 + 1;
                if lch >= cand_n { break; }
                let mut sm = lch;
                let rch = lch + 1;
                if rch < cand_n {
                    if cand_dist[rch] < cand_dist[lch] || (cand_dist[rch] == cand_dist[lch] && cand_id[rch] < cand_id[lch]) {
                        sm = rch;
                    }
                }
                if cand_dist[p] < cand_dist[sm] || (cand_dist[p] == cand_dist[sm] && cand_id[p] <= cand_id[sm]) {
                    break;
                }
                cand_id.swap(p, sm);
                cand_dist.swap(p, sm);
                p = sm;
            }
        }

        let mut worst_d = res_dist[res_n - 1];
        let mut worst_id = res_id[res_n - 1];
        if res_n >= ef && (cur_d > worst_d || (cur_d == worst_d && cur_id > worst_id)) {
            break;
        }

        let slot_off = if lvl == 0 { cur_id * m0 } else { 2048 * m0 + ((lvl - 1) * 2048 + cur_id) * m_max };
        let deg = adj_deg[lvl * 2048 + cur_id] as usize;
        for k in 0..deg {
            let nb = adj_list[slot_off + k] as usize;
            if vis[nb] != vis_gen {
                vis[nb] = vis_gen;
                hops += 1;
                let nd = if is_vec_q { l2_sq_q(vecs, q, q_off, dim, nb) } else { l2_sq(vecs, dim, nb, q_node) };
                worst_d = res_dist[res_n - 1];
                worst_id = res_id[res_n - 1];
                if res_n < ef || nd < worst_d || (nd == worst_d && nb < worst_id) {
                    let mut cp = cand_n;
                    cand_id[cp] = nb;
                    cand_dist[cp] = nd;
                    cand_n += 1;
                    while cp > 0 {
                        let par = (cp - 1) / 2;
                        if cand_dist[par] < cand_dist[cp] || (cand_dist[par] == cand_dist[cp] && cand_id[par] <= cand_id[cp]) {
                            break;
                        }
                        cand_id.swap(par, cp);
                        cand_dist.swap(par, cp);
                        cp = par;
                    }
                    let mut pos = res_n;
                    if res_n < ef { res_n += 1; } else { pos = res_n - 1; }
                    while pos > 0 {
                        let pd = res_dist[pos - 1];
                        let pi = res_id[pos - 1];
                        if nd < pd || (nd == pd && nb < pi) {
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
    (res_n, hops)
}

fn main() {
    const MOD_V: i64 = 1000000007;
    let (n_nodes, dim, m_max, m0, ef_const, ef_search, n_levels, n_queries) = (2048usize, 16usize, 8usize, 16usize, 16usize, 24usize, 4usize, 1600usize);
    let mut rng: i64 = 31415926;

    let mut vecs = vec![0i64; n_nodes * dim];
    for v in vecs.iter_mut() {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        *v = (rng & 255) - 128;
    }
    let mut node_lvl = vec![0usize; n_nodes];
    for lv in node_lvl.iter_mut() {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let r = (rng >> 8) & 63;
        *lv = if r == 0 { 3 } else if r <= 3 { 2 } else if r <= 15 { 1 } else { 0 };
    }

    let mut adj_deg = vec![0i64; n_levels * n_nodes];
    let mut adj_list = vec![0i64; n_nodes * m0 + 3 * n_nodes * m_max];
    let mut vis = vec![0i64; n_nodes];
    let mut vis_gen = 0i64;
    let mut cand_id = vec![0usize; n_nodes];
    let mut cand_dist = vec![0i64; n_nodes];
    let mut res_id = vec![0usize; n_nodes];
    let mut res_dist = vec![0i64; n_nodes];
    let dummy_q = vec![0i64; dim];

    let mut entry = 0usize;
    let mut max_lvl = node_lvl[0];
    let mut total_hops: i64 = 0;

    for u in 1..n_nodes {
        let ulvl = node_lvl[u];
        let mut cur = entry;
        let mut cur_d = l2_sq(&vecs, dim, cur, u);
        for lv in (ulvl + 1..=max_lvl).rev() {
            let mut changed = true;
            while changed {
                changed = false;
                let slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                let deg = adj_deg[lv * n_nodes + cur] as usize;
                for k in 0..deg {
                    let nb = adj_list[slot_off + k] as usize;
                    total_hops += 1;
                    let nd = l2_sq(&vecs, dim, nb, u);
                    if nd < cur_d || (nd == cur_d && nb < cur) {
                        cur_d = nd; cur = nb; changed = true;
                    }
                }
            }
        }
        let top_l = ulvl.min(max_lvl);
        for lv in (0..=top_l).rev() {
            vis_gen += 1;
            let (res_n, hops) = search_layer(
                &vecs, dim, &dummy_q, 0, false, u, cur, lv, ef_const,
                &adj_deg, &adj_list, m0, m_max, &mut vis, vis_gen,
                &mut cand_id, &mut cand_dist, &mut res_id, &mut res_dist,
            );
            total_hops += hops;
            let m_lim = if lv == 0 { m0 } else { m_max };
            let take = res_n.min(m_lim);
            let u_off = if lv == 0 { u * m0 } else { n_nodes * m0 + ((lv - 1) * n_nodes + u) * m_max };
            for k in 0..take {
                let nb = res_id[k];
                adj_list[u_off + k] = nb as i64;
                adj_deg[lv * n_nodes + u] = (k + 1) as i64;
                let nb_off = if lv == 0 { nb * m0 } else { n_nodes * m0 + ((lv - 1) * n_nodes + nb) * m_max };
                let nb_deg = adj_deg[lv * n_nodes + nb] as usize;
                if nb_deg < m_lim {
                    adj_list[nb_off + nb_deg] = u as i64;
                    adj_deg[lv * n_nodes + nb] = (nb_deg + 1) as i64;
                } else {
                    let du = l2_sq(&vecs, dim, nb, u);
                    let mut worst_idx = -1isize;
                    let mut worst_val = du;
                    for j in 0..nb_deg {
                        let dj = l2_sq(&vecs, dim, nb, adj_list[nb_off + j] as usize);
                        if dj > worst_val { worst_val = dj; worst_idx = j as isize; }
                    }
                    if worst_idx >= 0 {
                        adj_list[nb_off + worst_idx as usize] = u as i64;
                    }
                }
            }
            if res_n > 0 { cur = res_id[0]; }
        }
        if ulvl > max_lvl { max_lvl = ulvl; entry = u; }
    }

    let mut queries = vec![0i64; n_queries * dim];
    for qv in queries.iter_mut() {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        *qv = (rng & 255) - 128;
    }

    let mut ck: i64 = 0;
    for qi in 0..n_queries {
        let q_off = qi * dim;
        let mut cur = entry;
        let mut cur_d = l2_sq_q(&vecs, &queries, q_off, dim, cur);
        for lv in (1..=max_lvl).rev() {
            let mut changed = true;
            while changed {
                changed = false;
                let slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                let deg = adj_deg[lv * n_nodes + cur] as usize;
                for k in 0..deg {
                    let nb = adj_list[slot_off + k] as usize;
                    total_hops += 1;
                    let nd = l2_sq_q(&vecs, &queries, q_off, dim, nb);
                    if nd < cur_d || (nd == cur_d && nb < cur) {
                        cur_d = nd; cur = nb; changed = true;
                    }
                }
            }
        }
        vis_gen += 1;
        let (res_n, hops) = search_layer(
            &vecs, dim, &queries, q_off, true, 0, cur, 0, ef_search,
            &adj_deg, &adj_list, m0, m_max, &mut vis, vis_gen,
            &mut cand_id, &mut cand_dist, &mut res_id, &mut res_dist,
        );
        total_hops += hops;
        let top_k = res_n.min(8);
        let mut h: i64 = 0;
        for k in 0..top_k {
            h = (h * 131 + (res_id[k] as i64) * 17 + (res_dist[k] & 65535)) % MOD_V;
        }
        ck = (ck * 31 + h) % MOD_V;
    }
    println!("{}\n{}", total_hops, ck);
}
