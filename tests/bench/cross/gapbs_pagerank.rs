fn main() {
    let n = 8192usize;
    let m = 98304usize;
    let iters = 150usize;
    let damp = 0.85;

    let mut u_arr = vec![0usize; m];
    let mut v_arr = vec![0usize; m];
    let mut out_deg = vec![0usize; n];
    let mut in_deg = vec![0usize; n];

    let mut rng: i64 = 123456789;
    for i in 0..m {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let u = if (rng & 3) == 0 {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            (rng & 255) as usize
        } else {
            ((rng >> 8) & 8191) as usize
        };
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let mut v = ((rng >> 8) & 8191) as usize;
        if v == u { v = (v + 1) & 8191; }
        u_arr[i] = u;
        v_arr[i] = v;
        out_deg[u] += 1;
        in_deg[v] += 1;
    }

    let mut row_ptr = vec![0usize; n + 1];
    let mut cur_pos = vec![0usize; n];
    let mut acc_p = 0usize;
    for i in 0..n {
        cur_pos[i] = acc_p;
        acc_p += in_deg[i];
        row_ptr[i + 1] = acc_p;
    }
    let mut col_idx = vec![0usize; m];
    for i in 0..m {
        let v = v_arr[i];
        col_idx[cur_pos[v]] = u_arr[i];
        cur_pos[v] += 1;
    }

    let mut dangling = Vec::new();
    for i in 0..n {
        if out_deg[i] == 0 { dangling.push(i); }
    }

    let inv_n = 1.0 / (n as f64);
    let base_score = (1.0 - damp) * inv_n;
    let mut scores = vec![inv_n; n];
    let mut next_scores = vec![0.0; n];
    let mut contrib = vec![0.0; n];

    let mut last_l1 = 0.0;
    for _ in 0..iters {
        let mut dsum = 0.0;
        for &di in &dangling { dsum += scores[di]; }
        let d_term = base_score + damp * dsum * inv_n;
        for i in 0..n {
            let od = out_deg[i];
            contrib[i] = if od > 0 { scores[i] / (od as f64) } else { 0.0 };
        }
        let mut l1 = 0.0;
        for v in 0..n {
            let mut sum = 0.0;
            for e in row_ptr[v]..row_ptr[v + 1] {
                sum += contrib[col_idx[e]];
            }
            let ns = d_term + damp * sum;
            next_scores[v] = ns;
            l1 += (ns - scores[v]).abs();
        }
        scores.copy_from_slice(&next_scores);
        last_l1 = l1;
    }

    let mut top_id = 0usize;
    let mut top_val = scores[0];
    let mut top_sum = 0.0;
    for i in 0..n {
        if scores[i] > top_val { top_val = scores[i]; top_id = i; }
        if (i & 31) == 0 { top_sum += scores[i]; }
    }
    let scaled = last_l1 * 10000000.0 + top_sum * 10000000.0 + top_val * 10000000.0;
    println!("{}\n{}", top_id, (scaled + 0.5).floor() as i64);
}
