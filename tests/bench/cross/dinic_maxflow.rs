const MOD_V: i64 = 1_000_000_007;
const N_VERTS: usize = 512;
const SRC: usize = 0;
const SINK: usize = 511;
const LAYERS: usize = 15;
const PER: usize = 34;
const INF_CAP: i64 = 1_000_000_000_000;
const MAX_EDGES: usize = 6600;

struct Dinic {
    head: [i32; N_VERTS],
    to: [usize; MAX_EDGES],
    cap: [i64; MAX_EDGES],
    nxt: [i32; MAX_EDGES],
    level: [i32; N_VERTS],
    q: [usize; N_VERTS],
    cur: [i32; N_VERTS],
    ecnt: usize,
}

impl Dinic {
    fn new() -> Self {
        Self {
            head: [-1; N_VERTS],
            to: [0; MAX_EDGES],
            cap: [0; MAX_EDGES],
            nxt: [-1; MAX_EDGES],
            level: [-1; N_VERTS],
            q: [0; N_VERTS],
            cur: [-1; N_VERTS],
            ecnt: 0,
        }
    }

    fn add_edge(&mut self, u: usize, v: usize, c: i64) {
        let e = self.ecnt;
        self.to[e] = v;
        self.cap[e] = c;
        self.nxt[e] = self.head[u];
        self.head[u] = e as i32;
        let e2 = e + 1;
        self.to[e2] = u;
        self.cap[e2] = 0;
        self.nxt[e2] = self.head[v];
        self.head[v] = e2 as i32;
        self.ecnt = e + 2;
    }

    fn dfs(&mut self, u: usize, pushed: i64) -> i64 {
        if u == SINK || pushed == 0 {
            return pushed;
        }
        let mut e = self.cur[u];
        while e != -1 {
            self.cur[u] = e;
            let eu = e as usize;
            if self.cap[eu] > 0 {
                let v = self.to[eu];
                if self.level[v] == self.level[u] + 1 {
                    let mn = if pushed < self.cap[eu] { pushed } else { self.cap[eu] };
                    let tr = self.dfs(v, mn);
                    if tr > 0 {
                        self.cap[eu] -= tr;
                        self.cap[eu ^ 1] += tr;
                        return tr;
                    }
                }
            }
            e = self.nxt[eu];
        }
        0
    }
}

fn main() {
    let mut d = Box::new(Dinic::new());
    let mut total_flow: i64 = 0;
    let mut ck: i64 = 0;

    for g in 0i64..64 {
        let mut rng: i64 = (1234567 + g * 1000003) & 2147483647;
        d.ecnt = 0;
        d.head.fill(-1);

        for j in 0..PER {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            d.add_edge(SRC, 1 + j, 80 + ((rng >> 8) % 320));
        }

        for layer in 0..LAYERS {
            let base = 1 + layer * PER;
            for j in 0..PER {
                let u = base + j;
                if layer + 1 < LAYERS {
                    let nbase = 1 + (layer + 1) * PER;
                    for k in 0..5 {
                        rng = (rng * 1103515245 + 12345) & 2147483647;
                        let dst = (j + k * 7 + (((rng >> 16) % 5) as usize)) % PER;
                        d.add_edge(u, nbase + dst, 12 + ((rng >> 8) % 110));
                    }
                }
                if layer + 2 < LAYERS && (j & 1) == 0 {
                    let sbase = 1 + (layer + 2) * PER;
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    let dst = (j + 11 + (((rng >> 16) % 7) as usize)) % PER;
                    d.add_edge(u, sbase + dst, 15 + ((rng >> 8) % 60));
                }
                rng = (rng * 1103515245 + 12345) & 2147483647;
                d.add_edge(u, base + ((j + 1) % PER), 5 + ((rng >> 8) % 45));
            }
        }

        let lbase = 1 + (LAYERS - 1) * PER;
        for j in 0..PER {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            d.add_edge(lbase + j, SINK, 80 + ((rng >> 8) % 320));
        }

        let mut flow: i64 = 0;
        let mut phases: i64 = 0;
        loop {
            d.level.fill(-1);
            d.level[SRC] = 0;
            let mut qh = 0usize;
            let mut qt = 1usize;
            d.q[0] = SRC;
            while qh < qt {
                let u = d.q[qh];
                qh += 1;
                let mut e = d.head[u];
                while e != -1 {
                    let eu = e as usize;
                    if d.cap[eu] > 0 {
                        let v = d.to[eu];
                        if d.level[v] < 0 {
                            d.level[v] = d.level[u] + 1;
                            d.q[qt] = v;
                            qt += 1;
                        }
                    }
                    e = d.nxt[eu];
                }
            }
            if d.level[SINK] < 0 {
                break;
            }
            phases += 1;
            d.cur.copy_from_slice(&d.head);
            loop {
                let p = d.dfs(SRC, INF_CAP);
                if p == 0 {
                    break;
                }
                flow += p;
            }
        }
        total_flow += flow;
        ck = (ck * 31 + flow * 17 + phases * 7) % MOD_V;
    }

    println!("{}\n{}", total_flow, ck);
}
