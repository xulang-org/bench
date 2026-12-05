struct HavlakCFG {
    out_head: Vec<isize>, out_to: Vec<usize>, out_next: Vec<isize>, out_cnt: usize,
    in_head: Vec<isize>, in_from: Vec<usize>, in_next: Vec<isize>, in_cnt: usize,
    n_nodes: usize,
}
impl HavlakCFG {
    fn new(max_n: usize, max_e: usize) -> Self {
        Self {
            out_head: vec![-1; max_n], out_to: vec![0; max_e], out_next: vec![-1; max_e], out_cnt: 0,
            in_head: vec![-1; max_n], in_from: vec![0; max_e], in_next: vec![-1; max_e], in_cnt: 0, n_nodes: 0,
        }
    }
    fn add_edge(&mut self, u: usize, v: usize) {
        let oe = self.out_cnt; self.out_cnt += 1;
        self.out_to[oe] = v; self.out_next[oe] = self.out_head[u]; self.out_head[u] = oe as isize;
        let ie = self.in_cnt; self.in_cnt += 1;
        self.in_from[ie] = u; self.in_next[ie] = self.in_head[v]; self.in_head[v] = ie as isize;
        self.n_nodes = self.n_nodes.max(u + 1).max(v + 1);
    }
    fn build_diamond(&mut self, s: usize) -> usize {
        self.add_edge(s, s + 1); self.add_edge(s, s + 2);
        self.add_edge(s + 1, s + 3); self.add_edge(s + 2, s + 3);
        s + 3
    }
    fn build_straight(&mut self, s: usize, n: usize) -> usize {
        for i in 0..n { self.add_edge(s + i, s + i + 1); }
        s + n
    }
    fn build_base_loop(&mut self, from_n: usize) -> usize {
        let header = self.build_straight(from_n, 1);
        let d1 = self.build_diamond(header);
        let d11 = self.build_straight(d1, 1);
        let d2 = self.build_diamond(d11);
        let footer = self.build_straight(d2, 1);
        self.add_edge(d2, d11); self.add_edge(d1, header); self.add_edge(footer, from_n);
        self.build_straight(footer, 1)
    }
}
fn uf_find(uf: &mut [usize], x: usize) -> usize {
    let mut r = x;
    while uf[r] != r { r = uf[r]; }
    let mut c = x;
    while c != r { let nx = uf[c]; uf[c] = r; c = nx; }
    r
}

fn main() {
    const MOD_V: i64 = 1000000007;
    const MAX_N: usize = 2048;
    const MAX_E: usize = 8192;
    let mut cfg = HavlakCFG::new(MAX_N, MAX_E);
    cfg.add_edge(0, 2);
    for _ in 0..8 {
        let mut cur = 2usize;
        for _ in 0..6 { cur = cfg.build_base_loop(cur); }
        let ns = cfg.n_nodes;
        cfg.add_edge(cur, ns);
        let d = cfg.build_diamond(ns);
        cfg.add_edge(d, 3);
    }
    let last_bb = cfg.n_nodes - 1;
    cfg.add_edge(last_bb, 1);

    let n = cfg.n_nodes;
    let mut number = vec![-1isize; n];
    let mut nodes_by_dfs = vec![0usize; n];
    let mut last_dfs = vec![0isize; n];
    let mut header = vec![0usize; n];
    let mut node_type = vec![1i64; n];
    let mut uf = vec![0usize; n];
    let mut dfs_stk_node = vec![0usize; n];
    let mut dfs_stk_edge = vec![-1isize; n];
    let mut work = vec![0usize; n];
    let mut pool_mark = vec![0i64; n];
    let mut bp_head = vec![-1isize; n];
    let mut nbp_head = vec![-1isize; n];
    let mut bp_val = vec![0usize; MAX_E];
    let mut bp_next = vec![-1isize; MAX_E];
    let mut nbp_val = vec![0usize; MAX_E];
    let mut nbp_next = vec![-1isize; MAX_E];

    let mut total_loops: i64 = 0;
    let mut ck: i64 = 0;
    for _ in 0..500 {
        for i in 0..n {
            number[i] = -1; last_dfs[i] = -1; header[i] = 0; node_type[i] = 1; uf[i] = i;
            bp_head[i] = -1; nbp_head[i] = -1; pool_mark[i] = 0;
        }
        node_type[0] = 0; number[0] = 0; nodes_by_dfs[0] = 0;
        let mut dfs_cnt = 1usize;
        dfs_stk_node[0] = 0; dfs_stk_edge[0] = cfg.out_head[0];
        let mut sp = 1usize;
        while sp > 0 {
            let u = dfs_stk_node[sp - 1];
            let e = dfs_stk_edge[sp - 1];
            if e != -1 {
                let eu = e as usize;
                dfs_stk_edge[sp - 1] = cfg.out_next[eu];
                let v = cfg.out_to[eu];
                if number[v] == -1 {
                    number[v] = dfs_cnt as isize; nodes_by_dfs[dfs_cnt] = v; dfs_cnt += 1;
                    dfs_stk_node[sp] = v; dfs_stk_edge[sp] = cfg.out_head[v]; sp += 1;
                }
            } else {
                last_dfs[u] = (dfs_cnt - 1) as isize;
                sp -= 1;
            }
        }

        let (mut bp_cnt, mut nbp_cnt) = (0usize, 0usize);
        for w_dfs in 0..dfs_cnt {
            let w = nodes_by_dfs[w_dfs];
            let mut ie = cfg.in_head[w];
            while ie != -1 {
                let ieu = ie as usize;
                let v = cfg.in_from[ieu];
                if number[v] != -1 {
                    let vn = number[v] as usize;
                    if (w_dfs as isize) <= number[v] && number[v] <= last_dfs[w] {
                        bp_val[bp_cnt] = vn; bp_next[bp_cnt] = bp_head[w_dfs]; bp_head[w_dfs] = bp_cnt as isize; bp_cnt += 1;
                    } else {
                        nbp_val[nbp_cnt] = vn; nbp_next[nbp_cnt] = nbp_head[w_dfs]; nbp_head[w_dfs] = nbp_cnt as isize; nbp_cnt += 1;
                    }
                }
                ie = cfg.in_next[ieu];
            }
        }

        let mut loops_found: i64 = 0;
        let mut mark_gen: i64 = 0;
        for w_dfs in (0..dfs_cnt).rev() {
            let mut node_pool_cnt = 0usize;
            let mut be = bp_head[w_dfs];
            while be != -1 {
                let beu = be as usize;
                let v_dfs = bp_val[beu];
                if v_dfs != w_dfs { mark_gen += 1; work[node_pool_cnt] = uf_find(&mut uf, v_dfs); node_pool_cnt += 1; }
                else { node_type[w_dfs] = 3; }
                be = bp_next[beu];
            }
            if node_pool_cnt > 0 {
                mark_gen += 1;
                let mut wl_len = 0usize;
                for pi in 0..node_pool_cnt {
                    let nd = work[pi];
                    if pool_mark[nd] != mark_gen { pool_mark[nd] = mark_gen; work[wl_len] = nd; wl_len += 1; }
                }
                node_type[w_dfs] = 2;
                let mut wi = 0usize;
                while wi < wl_len {
                    let x = work[wi]; wi += 1;
                    let mut ne = nbp_head[x];
                    while ne != -1 {
                        let neu = ne as usize;
                        let y = uf_find(&mut uf, nbp_val[neu]);
                        if (y as isize) < (w_dfs as isize) || (y as isize) > last_dfs[w_dfs] {
                            node_type[w_dfs] = 4;
                        } else if y != w_dfs && pool_mark[y] != mark_gen {
                            pool_mark[y] = mark_gen; work[wl_len] = y; wl_len += 1;
                        }
                        ne = nbp_next[neu];
                    }
                }
                for pi in 0..wl_len { let nd = work[pi]; header[nd] = w_dfs; uf[nd] = w_dfs; }
                loops_found += 1;
            } else if node_type[w_dfs] == 3 {
                loops_found += 1;
            }
        }
        total_loops += loops_found;
        let mut h = loops_found;
        for i in 0..dfs_cnt { h = (h * 131 + (header[i] as i64) * 7 + node_type[i]) % MOD_V; }
        ck = (ck * 31 + h) % MOD_V;
    }
    println!("{}\n{}", total_loops, ck);
}
