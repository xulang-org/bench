fn sort_slice(arr: &mut [usize], lo: usize, hi: usize) {
    for i in (lo + 1)..hi {
        let key = arr[i];
        let mut j = i;
        while j > lo && arr[j - 1] > key {
            arr[j] = arr[j - 1];
            j -= 1;
        }
        arr[j] = key;
    }
}

fn main() {
    const MOD_V: i64 = 1000000007;
    const N: usize = 4096;
    const RAW_M: usize = 65536;

    let mut raw_u = vec![0usize; RAW_M];
    let mut raw_v = vec![0usize; RAW_M];
    let mut raw_deg = vec![0usize; N];

    let mut rng: i64 = 77112233;
    for i in 0..RAW_M {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let (mut u, mut v) = if (rng & 3) != 0 {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let base = (((rng >> 12) & 7) * 512) as usize;
            let u0 = base + (rng & 255) as usize;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let v0 = base + (rng & 255) as usize;
            (u0, v0)
        } else {
            let u0 = ((rng >> 8) & 4095) as usize;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let v0 = ((rng >> 8) & 4095) as usize;
            (u0, v0)
        };
        if u == v { v = (v + 1) & 4095; }
        if u > v { std::mem::swap(&mut u, &mut v); }
        raw_u[i] = u; raw_v[i] = v;
        raw_deg[u] += 1; raw_deg[v] += 1;
    }

    let mut u_ptr = vec![0usize; N + 1];
    let mut u_cur = vec![0usize; N];
    let mut acc = 0usize;
    for i in 0..N { u_cur[i] = acc; acc += raw_deg[i]; u_ptr[i + 1] = acc; }
    let mut u_adj = vec![0usize; acc];
    for i in 0..RAW_M {
        let (u, v) = (raw_u[i], raw_v[i]);
        u_adj[u_cur[u]] = v; u_cur[u] += 1;
        u_adj[u_cur[v]] = u; u_cur[v] += 1;
    }

    let mut true_deg = vec![0usize; N];
    let mut dedup_end = vec![0usize; N];
    for i in 0..N {
        let (beg, end_p) = (u_ptr[i], u_ptr[i + 1]);
        sort_slice(&mut u_adj, beg, end_p);
        let mut w = beg;
        let mut prev: isize = -1;
        for r in beg..end_p {
            let val = u_adj[r];
            if val as isize != prev { u_adj[w] = val; w += 1; prev = val as isize; }
        }
        dedup_end[i] = w;
        true_deg[i] = w - beg;
    }

    let mut dir_deg = vec![0usize; N];
    for u in 0..N {
        let du = true_deg[u];
        for r in u_ptr[u]..dedup_end[u] {
            let v = u_adj[r];
            let dv = true_deg[v];
            if du < dv || (du == dv && u < v) { dir_deg[u] += 1; }
        }
    }

    let mut row_ptr = vec![0usize; N + 1];
    let mut dir_m = 0usize;
    for i in 0..N { dir_m += dir_deg[i]; row_ptr[i + 1] = dir_m; }
    let mut col_idx = vec![0usize; dir_m];
    for u in 0..N {
        let du = true_deg[u];
        let mut w = row_ptr[u];
        for r in u_ptr[u]..dedup_end[u] {
            let v = u_adj[r];
            let dv = true_deg[v];
            if du < dv || (du == dv && u < v) { col_idx[w] = v; w += 1; }
        }
        sort_slice(&mut col_idx, row_ptr[u], w);
    }

    let mut total_tris: i64 = 0;
    let mut ck: i64 = 0;
    for pass in 0..24i64 {
        let mut tris: i64 = 0;
        let mut h: i64 = 0;
        for u in 0..N {
            let (u_beg, u_end) = (row_ptr[u], row_ptr[u + 1]);
            for ei in u_beg..u_end {
                let v = col_idx[ei];
                let (mut p1, mut p2, v_end) = (u_beg, row_ptr[v], row_ptr[v + 1]);
                while p1 < u_end && p2 < v_end {
                    let (a, b) = (col_idx[p1], col_idx[p2]);
                    if a == b {
                        tris += 1;
                        h = (h * 33 + a as i64 + u as i64 + pass) % MOD_V;
                        p1 += 1; p2 += 1;
                    } else if a < b { p1 += 1; } else { p2 += 1; }
                }
            }
        }
        total_tris += tris;
        ck = (ck * 31 + h) % MOD_V;
    }
    println!("{}\n{}", total_tris, ck);
}
