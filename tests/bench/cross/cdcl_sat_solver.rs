fn lit_var(lit: i64) -> usize { (lit >> 1) as usize }
fn lit_neg(lit: i64) -> i64 { lit ^ 1 }
fn lit_val(assign: &[i64], lit: i64) -> i64 {
    let v = assign[(lit >> 1) as usize];
    if v == -1 { -1 } else if (lit & 1) == 0 { v } else { 1 - v }
}
fn link_watch(w_head: &mut [isize], w_next: &mut [isize], slot: usize, lit: i64) {
    let lu = lit as usize;
    w_next[slot] = w_head[lu];
    w_head[lu] = slot as isize;
}

fn solve_cnf(n_vars: usize, orig_lits: &[i64], orig_off: &[usize], orig_len: &[usize], n_orig: usize) -> i64 {
    const MAX_CLAUSES: usize = 8192;
    const MAX_LITS: usize = 65536;
    let mut c_off = vec![0usize; MAX_CLAUSES];
    let mut c_len = vec![0usize; MAX_CLAUSES];
    let mut c_w0 = vec![0usize; MAX_CLAUSES];
    let mut c_w1 = vec![0usize; MAX_CLAUSES];
    let mut lits = vec![0i64; MAX_LITS];
    let mut w_head = vec![-1isize; n_vars * 2];
    let mut w_next = vec![-1isize; MAX_CLAUSES * 2];

    let (mut n_clauses, mut lit_top) = (0usize, 0usize);
    for ci in 0..n_orig {
        let (cl, co) = (orig_len[ci], orig_off[ci]);
        c_off[ci] = lit_top; c_len[ci] = cl;
        for k in 0..cl { lits[lit_top + k] = orig_lits[co + k]; }
        lit_top += cl;
        if cl >= 2 {
            c_w0[ci] = 0; c_w1[ci] = 1;
            link_watch(&mut w_head, &mut w_next, ci * 2, lit_neg(lits[c_off[ci]]));
            link_watch(&mut w_head, &mut w_next, ci * 2 + 1, lit_neg(lits[c_off[ci] + 1]));
        }
        n_clauses += 1;
    }

    let mut assign = vec![-1i64; n_vars];
    let mut level = vec![0usize; n_vars];
    let mut reason = vec![-1isize; n_vars];
    let mut act = vec![0i64; n_vars];
    let mut seen = vec![0i64; n_vars];
    let mut trail = vec![0i64; n_vars];
    let mut trail_lim = vec![0usize; n_vars];
    for i in 0..lit_top { act[lit_var(lits[i])] += 1; }
    let mut learnt = vec![0i64; n_vars + 4];

    let (mut trail_sz, mut qhead, mut cur_lvl) = (0usize, 0usize, 0usize);
    let (mut conflicts, mut act_inc) = (0i64, 16i64);

    for ci in 0..n_orig {
        if c_len[ci] == 1 {
            let lit = lits[c_off[ci]];
            let v = lit_var(lit);
            let want = 1 - (lit & 1);
            if assign[v] == -1 {
                assign[v] = want; level[v] = 0; reason[v] = ci as isize;
                trail[trail_sz] = lit; trail_sz += 1;
            } else if assign[v] != want {
                return -(conflicts + 1);
            }
        }
    }

    loop {
        let mut confl: isize = -1;
        while qhead < trail_sz && confl == -1 {
            let p_lit = trail[qhead]; qhead += 1;
            let mut slot = w_head[p_lit as usize];
            w_head[p_lit as usize] = -1;
            while slot != -1 {
                let su = slot as usize;
                let nxt_slot = w_next[su];
                let c = su >> 1;
                let which = su & 1;
                let (off, cl) = (c_off[c], c_len[c]);
                let (i0, i1) = (c_w0[c], c_w1[c]);
                let (other_idx, false_idx) = if which == 0 { (i1, i0) } else { (i0, i1) };
                let first = lits[off + other_idx];
                if lit_val(&assign, first) == 1 {
                    link_watch(&mut w_head, &mut w_next, su, p_lit);
                } else {
                    let mut found: isize = -1;
                    for k in 0..cl {
                        if k != other_idx && k != false_idx && lit_val(&assign, lits[off + k]) != 0 {
                            found = k as isize; break;
                        }
                    }
                    if found != -1 {
                        let fu = found as usize;
                        if which == 0 { c_w0[c] = fu; } else { c_w1[c] = fu; }
                        link_watch(&mut w_head, &mut w_next, su, lit_neg(lits[off + fu]));
                    } else {
                        link_watch(&mut w_head, &mut w_next, su, p_lit);
                        if lit_val(&assign, first) == 0 {
                            confl = c as isize;
                            let mut rem = nxt_slot;
                            while rem != -1 {
                                let ru = rem as usize;
                                let rn = w_next[ru];
                                link_watch(&mut w_head, &mut w_next, ru, p_lit);
                                rem = rn;
                            }
                            break;
                        } else {
                            let v = lit_var(first);
                            assign[v] = 1 - (first & 1); level[v] = cur_lvl; reason[v] = c as isize;
                            trail[trail_sz] = first; trail_sz += 1;
                        }
                    }
                }
                slot = nxt_slot;
            }
        }
        if confl != -1 {
            conflicts += 1;
            if cur_lvl == 0 { return -(conflicts + 1); }
            seen.fill(0);
            let (mut l_len, mut counter, mut c_cur) = (1usize, 0i64, confl as usize);
            let mut p_lit = -1i64;
            let mut ti = trail_sz - 1;
            loop {
                let (off, cl) = (c_off[c_cur], c_len[c_cur]);
                for k in 0..cl {
                    let ql = lits[off + k];
                    let qv = lit_var(ql);
                    if seen[qv] == 0 && level[qv] > 0 && (p_lit == -1 || qv != lit_var(p_lit)) {
                        seen[qv] = 1; act[qv] += act_inc;
                        if level[qv] == cur_lvl { counter += 1; } else { learnt[l_len] = ql; l_len += 1; }
                    }
                }
                while seen[lit_var(trail[ti])] == 0 { ti -= 1; }
                p_lit = trail[ti];
                if ti > 0 { ti -= 1; }
                let pv = lit_var(p_lit);
                seen[pv] = 0; counter -= 1;
                if counter <= 0 { break; }
                c_cur = reason[pv] as usize;
            }
            learnt[0] = lit_neg(p_lit);
            let (mut bt_lvl, mut bt_idx) = (0usize, 1usize);
            if l_len > 1 {
                for k in 1..l_len {
                    let lv = level[lit_var(learnt[k])];
                    if lv > bt_lvl { bt_lvl = lv; bt_idx = k; }
                }
                learnt.swap(1, bt_idx);
            }
            while trail_sz > trail_lim[bt_lvl] {
                trail_sz -= 1;
                let tv = lit_var(trail[trail_sz]);
                assign[tv] = -1; reason[tv] = -1;
            }
            cur_lvl = bt_lvl; qhead = trail_sz;
            let mut nc: isize = -1;
            if n_clauses < MAX_CLAUSES && lit_top + l_len <= MAX_LITS {
                let ncu = n_clauses; nc = ncu as isize; n_clauses += 1;
                c_off[ncu] = lit_top; c_len[ncu] = l_len;
                for k in 0..l_len { lits[lit_top + k] = learnt[k]; }
                lit_top += l_len;
                if l_len >= 2 {
                    c_w0[ncu] = 0; c_w1[ncu] = 1;
                    link_watch(&mut w_head, &mut w_next, ncu * 2, lit_neg(lits[c_off[ncu]]));
                    link_watch(&mut w_head, &mut w_next, ncu * 2 + 1, lit_neg(lits[c_off[ncu] + 1]));
                }
            }
            let a_lit = learnt[0];
            let av = lit_var(a_lit);
            assign[av] = 1 - (a_lit & 1); level[av] = cur_lvl; reason[av] = nc;
            trail[trail_sz] = a_lit; trail_sz += 1;
            act_inc += 2;
            if act_inc > 4096 { for a in act.iter_mut() { *a >>= 2; } act_inc >>= 2; }
        } else {
            let mut best_v: isize = -1;
            let mut best_a: i64 = -1;
            for i in 0..n_vars { if assign[i] == -1 && act[i] > best_a { best_a = act[i]; best_v = i as isize; } }
            if best_v == -1 {
                for ci in 0..n_orig {
                    let (co, cl) = (orig_off[ci], orig_len[ci]);
                    let mut sat_c = false;
                    for k in 0..cl { if lit_val(&assign, orig_lits[co + k]) == 1 { sat_c = true; break; } }
                    if !sat_c { return -999999; }
                }
                let mut m_hash: i64 = 0;
                for i in 0..n_vars { m_hash = (m_hash * 3 + assign[i] + 1) & 65535; }
                return conflicts * 65536 + m_hash;
            }
            let bv = best_v as usize;
            trail_lim[cur_lvl] = trail_sz; cur_lvl += 1;
            let d_lit = (bv * 2 + (bv & 1)) as i64;
            assign[bv] = 1 - (d_lit & 1); level[bv] = cur_lvl; reason[bv] = -1;
            trail[trail_sz] = d_lit; trail_sz += 1;
        }
    }
}

fn main() {
    const MOD_V: i64 = 1000000007;
    let mut orig_lits = vec![0i64; 4096];
    let mut orig_off = vec![0usize; 1024];
    let mut orig_len = vec![0usize; 1024];
    let (mut rng, mut sat_count, mut ck) = (42424242i64, 0i64, 0i64);

    for inst in 0..480usize {
        let (n_vars, mut n_cl, mut lpos) = (if inst % 3 == 0 { 36usize } else { 40usize }, 0usize, 0usize);
        if (inst % 3) == 0 {
            let nv = 12usize;
            for v in 0..nv {
                orig_off[n_cl] = lpos; orig_len[n_cl] = 3;
                orig_lits[lpos] = ((v * 3) * 2) as i64; orig_lits[lpos + 1] = ((v * 3 + 1) * 2) as i64; orig_lits[lpos + 2] = ((v * 3 + 2) * 2) as i64;
                lpos += 3; n_cl += 1;
            }
            let n_edges = 30 + (inst % 14);
            for _ in 0..n_edges {
                rng = (rng * 1103515245 + 12345) & 2147483647; let u = (rng as usize) % nv;
                rng = (rng * 1103515245 + 12345) & 2147483647; let mut w = (rng as usize) % nv;
                if w == u { w = (w + 1) % nv; }
                for c in 0..3 {
                    orig_off[n_cl] = lpos; orig_len[n_cl] = 2;
                    orig_lits[lpos] = ((u * 3 + c) * 2 + 1) as i64; orig_lits[lpos + 1] = ((w * 3 + c) * 2 + 1) as i64;
                    lpos += 2; n_cl += 1;
                }
            }
        } else {
            let m_cl = 172 + (inst % 25);
            for _ in 0..m_cl {
                rng = (rng * 1103515245 + 12345) & 2147483647; let v0 = (rng as usize) % n_vars;
                rng = (rng * 1103515245 + 12345) & 2147483647; let mut v1 = (rng as usize) % n_vars;
                if v1 == v0 { v1 = (v1 + 1) % n_vars; }
                rng = (rng * 1103515245 + 12345) & 2147483647; let mut v2 = (rng as usize) % n_vars;
                while v2 == v0 || v2 == v1 { v2 = (v2 + 1) % n_vars; }
                rng = (rng * 1103515245 + 12345) & 2147483647;
                let (s0, s1, s2) = ((rng >> 4) & 1, (rng >> 5) & 1, (rng >> 6) & 1);
                orig_off[n_cl] = lpos; orig_len[n_cl] = 3;
                orig_lits[lpos] = (v0 * 2) as i64 + s0; orig_lits[lpos + 1] = (v1 * 2) as i64 + s1; orig_lits[lpos + 2] = (v2 * 2) as i64 + s2;
                lpos += 3; n_cl += 1;
            }
        }
        let res = solve_cnf(n_vars, &orig_lits, &orig_off, &orig_len, n_cl);
        assert_ne!(res, -999999);
        if res >= 0 { sat_count += 1; ck = (ck * 31 + res) % MOD_V; } else { ck = (ck * 31 - res) % MOD_V; }
    }
    println!("{}\n{}", sat_count, ck);
}
