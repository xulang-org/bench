struct DBState {
    v_val: Vec<i64>, v_det: Vec<isize>, v_mark: Vec<i64>, v_walk: Vec<i64>, v_stay: Vec<i64>, v_c_head: Vec<isize>, v_cnt: usize,
    c_kind: Vec<i64>, c_str: Vec<i64>, c_dir: Vec<i64>, c_sat: Vec<i64>, c_v1: Vec<isize>, c_v2: Vec<isize>, c_scale: Vec<isize>, c_off: Vec<isize>, c_cnt: usize,
    adj_c: Vec<usize>, adj_next: Vec<isize>, adj_cnt: usize,
    mark_gen: i64,
}

impl DBState {
    fn new() -> Self {
        let (max_v, max_c, max_adj) = (512, 1024, 2048);
        Self {
            v_val: vec![0; max_v], v_det: vec![-1; max_v], v_mark: vec![0; max_v], v_walk: vec![6; max_v], v_stay: vec![1; max_v], v_c_head: vec![-1; max_v], v_cnt: 0,
            c_kind: vec![0; max_c], c_str: vec![0; max_c], c_dir: vec![0; max_c], c_sat: vec![0; max_c], c_v1: vec![-1; max_c], c_v2: vec![-1; max_c], c_scale: vec![-1; max_c], c_off: vec![-1; max_c], c_cnt: 0,
            adj_c: vec![0; max_adj], adj_next: vec![-1; max_adj], adj_cnt: 0, mark_gen: 0,
        }
    }
    fn add_var(&mut self, val: i64) -> usize {
        let id = self.v_cnt; self.v_cnt += 1;
        self.v_val[id] = val; self.v_det[id] = -1; self.v_mark[id] = 0; self.v_walk[id] = 6; self.v_stay[id] = 1; self.v_c_head[id] = -1;
        id
    }
    fn link_vc(&mut self, v: usize, c: usize) {
        let idx = self.adj_cnt; self.adj_cnt += 1;
        self.adj_c[idx] = c; self.adj_next[idx] = self.v_c_head[v]; self.v_c_head[v] = idx as isize;
    }
    fn c_out(&self, c: usize) -> usize { (if self.c_dir[c] == 1 { self.c_v2[c] } else { self.c_v1[c] }) as usize }
    fn c_in(&self, c: usize) -> usize { (if self.c_dir[c] == 1 { self.c_v1[c] } else { self.c_v2[c] }) as usize }
    fn c_inputs_known(&self, c: usize, mark: i64) -> bool {
        let k = self.c_kind[c];
        if k <= 1 { return true; }
        let inp = self.c_in(c);
        if self.v_mark[inp] != mark && self.v_stay[inp] == 0 && self.v_det[inp] != -1 { return false; }
        if k == 3 {
            let (sc, of) = (self.c_scale[c] as usize, self.c_off[c] as usize);
            if self.v_mark[sc] != mark && self.v_stay[sc] == 0 && self.v_det[sc] != -1 { return false; }
            if self.v_mark[of] != mark && self.v_stay[of] == 0 && self.v_det[of] != -1 { return false; }
        }
        true
    }
    fn choose_method(&mut self, c: usize, mark: i64) {
        let k = self.c_kind[c];
        if k <= 1 {
            let v = self.c_v2[c] as usize;
            self.c_dir[c] = if self.v_mark[v] != mark && self.c_str[c] < self.v_walk[v] { 1 } else { 0 };
            return;
        }
        let (v1, v2) = (self.c_v1[c] as usize, self.c_v2[c] as usize);
        if self.v_mark[v1] == mark { self.c_dir[c] = if self.v_mark[v2] != mark && self.c_str[c] < self.v_walk[v2] { 1 } else { 0 }; return; }
        if self.v_mark[v2] == mark { self.c_dir[c] = if self.v_mark[v1] != mark && self.c_str[c] < self.v_walk[v1] { 2 } else { 0 }; return; }
        if self.v_walk[v1] < self.v_walk[v2] { self.c_dir[c] = if self.c_str[c] < self.v_walk[v1] { 2 } else { 0 }; }
        else { self.c_dir[c] = if self.c_str[c] < self.v_walk[v2] { 1 } else { 0 }; }
    }
    fn c_exec(&mut self, c: usize) {
        let k = self.c_kind[c];
        if k == 2 {
            let (v1, v2) = (self.c_v1[c] as usize, self.c_v2[c] as usize);
            if self.c_dir[c] == 1 { self.v_val[v2] = self.v_val[v1]; } else { self.v_val[v1] = self.v_val[v2]; }
        } else if k == 3 {
            let (v1, v2) = (self.c_v1[c] as usize, self.c_v2[c] as usize);
            let (s, o) = (self.v_val[self.c_scale[c] as usize], self.v_val[self.c_off[c] as usize]);
            if self.c_dir[c] == 1 { self.v_val[v2] = self.v_val[v1] * s + o; }
            else { let d = if s == 0 { 1 } else { s }; self.v_val[v1] = (self.v_val[v2] - o) / d; }
        }
    }
    fn recalc(&mut self, c: usize) {
        let (k, out_v) = (self.c_kind[c], self.c_out(c));
        if k <= 1 {
            self.v_walk[out_v] = self.c_str[c];
            self.v_stay[out_v] = if k == 0 { 1 } else { 0 };
            if self.v_stay[out_v] == 1 { self.c_exec(c); }
            return;
        }
        let inp_v = self.c_in(c);
        self.v_walk[out_v] = self.v_walk[inp_v].max(self.c_str[c]);
        let mut st = self.v_stay[inp_v];
        if k == 3 && (self.v_stay[self.c_scale[c] as usize] == 0 || self.v_stay[self.c_off[c] as usize] == 0) { st = 0; }
        self.v_stay[out_v] = st;
        if st == 1 { self.c_exec(c); }
    }
    fn incremental_add(&mut self, c_start: usize) {
        self.mark_gen += 1;
        let mark = self.mark_gen;
        let mut overridden = c_start as isize;
        let mut q = [0usize; 512];
        while overridden != -1 {
            let c = overridden as usize;
            overridden = -1;
            self.choose_method(c, mark);
            if self.c_dir[c] != 0 {
                let out_v = self.c_out(c);
                self.v_mark[out_v] = mark;
                overridden = self.v_det[out_v];
                if overridden != -1 { self.c_dir[overridden as usize] = 0; self.c_sat[overridden as usize] = 0; }
                self.v_det[out_v] = c as isize; self.c_sat[c] = 1;
                let mut qlen = 1usize; q[0] = out_v;
                let mut qi = 0usize;
                while qi < qlen {
                    let v = q[qi]; qi += 1;
                    let mut ai = self.v_c_head[v];
                    while ai != -1 {
                        let aiu = ai as usize;
                        let dc = self.adj_c[aiu];
                        if self.c_sat[dc] == 1 && dc as isize != self.v_det[v] {
                            self.recalc(dc);
                            q[qlen] = self.c_out(dc); qlen += 1;
                        }
                        ai = self.adj_next[aiu];
                    }
                }
            }
        }
    }
    fn add_constraint(&mut self, kind: i64, str_v: i64, v1: isize, v2: isize, sc: isize, off: isize) -> usize {
        let id = self.c_cnt; self.c_cnt += 1;
        self.c_kind[id] = kind; self.c_str[id] = str_v; self.c_dir[id] = 0; self.c_sat[id] = 0;
        self.c_v1[id] = v1; self.c_v2[id] = v2; self.c_scale[id] = sc; self.c_off[id] = off;
        if kind >= 2 { self.link_vc(v1 as usize, id); }
        self.link_vc(v2 as usize, id);
        if kind == 3 { self.link_vc(sc as usize, id); self.link_vc(off as usize, id); }
        self.incremental_add(id);
        id
    }
    fn make_plan_and_exec(&mut self, src_c: usize) -> i64 {
        self.mark_gen += 1;
        let mark = self.mark_gen;
        let mut todo = [0usize; 512];
        let mut tlen = 1usize; todo[0] = src_c;
        let mut executed: i64 = 0;
        let mut ti = 0usize;
        while ti < tlen {
            let c = todo[ti]; ti += 1;
            let out_v = self.c_out(c);
            if self.v_mark[out_v] != mark && self.c_inputs_known(c, mark) {
                self.c_exec(c); executed += 1; self.v_mark[out_v] = mark;
                let mut ai = self.v_c_head[out_v];
                while ai != -1 {
                    let aiu = ai as usize;
                    let dc = self.adj_c[aiu];
                    if self.c_sat[dc] == 1 && dc as isize != self.v_det[out_v] { todo[tlen] = dc; tlen += 1; }
                    ai = self.adj_next[aiu];
                }
            }
        }
        executed
    }
}

fn main() {
    const MOD_V: i64 = 1000000007;
    let mut total_exec: i64 = 0;
    let mut ck: i64 = 0;
    for rep in 0..120i64 {
        let mut db = DBState::new();
        let n = 100usize;
        let mut vars = Vec::with_capacity(n + 1);
        for _ in 0..=n { vars.push(db.add_var(0)); }
        for i in 0..n { db.add_constraint(2, 0, vars[i] as isize, vars[i + 1] as isize, -1, -1); }
        db.add_constraint(0, 4, -1, vars[n] as isize, -1, -1);
        let edit_c = db.add_constraint(1, 1, -1, vars[0] as isize, -1, -1);
        for i in 0..100i64 {
            db.v_val[vars[0]] = i + rep;
            total_exec += db.make_plan_and_exec(edit_c);
            ck = (ck * 31 + db.v_val[vars[n]]) % MOD_V;
        }

        let mut db2 = DBState::new();
        let scale_v = db2.add_var(10);
        let off_v = db2.add_var(1000);
        let mut dst = 0usize;
        for i in 0..n {
            let src = db2.add_var(i as i64);
            dst = db2.add_var(i as i64);
            db2.add_constraint(0, 4, -1, src as isize, -1, -1);
            db2.add_constraint(3, 0, src as isize, dst as isize, scale_v as isize, off_v as isize);
        }
        let edit_s = db2.add_constraint(1, 1, -1, scale_v as isize, -1, -1);
        db2.v_val[scale_v] = 5 + (rep % 7);
        total_exec += db2.make_plan_and_exec(edit_s);
        ck = (ck * 31 + db2.v_val[dst]) % MOD_V;

        let edit_o = db2.add_constraint(1, 1, -1, off_v as isize, -1, -1);
        db2.v_val[off_v] = 2000 + rep;
        total_exec += db2.make_plan_and_exec(edit_o);
        ck = (ck * 31 + db2.v_val[dst]) % MOD_V;
    }
    println!("{}\n{}", total_exec, ck);
}
