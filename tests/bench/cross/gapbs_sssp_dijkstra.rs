fn main() {
    const MOD_V: i64 = 1000000007;
    const N: usize = 8192;
    const M: usize = 65536;
    const INF_D: i64 = 1000000000000;

    let mut u_arr = vec![0usize; M];
    let mut v_arr = vec![0usize; M];
    let mut w_arr = vec![0i64; M];
    let mut deg = vec![0usize; N];

    let mut rng: i64 = 55667788;
    for i in 0..M {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let u = ((rng >> 8) & 8191) as usize;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let mut v = ((rng >> 8) & 8191) as usize;
        if v == u { v = (v + 1) & 8191; }
        rng = (rng * 1103515245 + 12345) & 2147483647;
        u_arr[i] = u; v_arr[i] = v; w_arr[i] = 1 + ((rng >> 8) & 255);
        deg[u] += 1;
    }

    let mut row_ptr = vec![0usize; N + 1];
    let mut cur_pos = vec![0usize; N];
    let mut acc_p = 0usize;
    for i in 0..N {
        cur_pos[i] = acc_p;
        acc_p += deg[i];
        row_ptr[i + 1] = acc_p;
    }
    let mut col_idx = vec![0usize; M];
    let mut col_w = vec![0i64; M];
    for i in 0..M {
        let u = u_arr[i];
        let p = cur_pos[u];
        col_idx[p] = v_arr[i];
        col_w[p] = w_arr[i];
        cur_pos[u] = p + 1;
    }

    let mut dist = vec![INF_D; N];
    let mut heap_d = vec![0i64; M + N];
    let mut heap_v = vec![0usize; M + N];
    let mut total_settled: i64 = 0;
    let mut ck: i64 = 0;

    for s_idx in 0..16usize {
        let src = (s_idx * 509 + 17) & 8191;
        dist.fill(INF_D);
        dist[src] = 0;
        let mut hsize = 1usize;
        heap_d[0] = 0; heap_v[0] = src;

        while hsize > 0 {
            let d = heap_d[0];
            let u = heap_v[0];
            hsize -= 1;
            if hsize > 0 {
                heap_d[0] = heap_d[hsize];
                heap_v[0] = heap_v[hsize];
                let mut p = 0usize;
                loop {
                    let lch = p * 2 + 1;
                    if lch >= hsize { break; }
                    let mut sm = lch;
                    let rch = lch + 1;
                    if rch < hsize && (heap_d[rch] < heap_d[lch] || (heap_d[rch] == heap_d[lch] && heap_v[rch] < heap_v[lch])) {
                        sm = rch;
                    }
                    if heap_d[p] < heap_d[sm] || (heap_d[p] == heap_d[sm] && heap_v[p] <= heap_v[sm]) { break; }
                    heap_d.swap(p, sm);
                    heap_v.swap(p, sm);
                    p = sm;
                }
            }
            if d == dist[u] {
                total_settled += 1;
                for e in row_ptr[u]..row_ptr[u + 1] {
                    let v = col_idx[e];
                    let nd = d + col_w[e];
                    if nd < dist[v] {
                        dist[v] = nd;
                        let mut cp = hsize;
                        heap_d[cp] = nd; heap_v[cp] = v;
                        hsize += 1;
                        while cp > 0 {
                            let par = (cp - 1) / 2;
                            if heap_d[par] < heap_d[cp] || (heap_d[par] == heap_d[cp] && heap_v[par] <= heap_v[cp]) { break; }
                            heap_d.swap(par, cp);
                            heap_v.swap(par, cp);
                            cp = par;
                        }
                    }
                }
            }
        }
        let mut h: i64 = 0;
        for &d in &dist {
            if d < INF_D { h = (h * 131 + d) % MOD_V; }
        }
        ck = (ck * 31 + h) % MOD_V;
    }
    println!("{}\n{}", total_settled, ck);
}
