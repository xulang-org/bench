fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n_pairs = 120;
    let seq_len = 256;
    let match_s: i64 = 3;
    let mismatch_s: i64 = -2;
    let gap_open: i64 = -5;
    let gap_ext: i64 = -1;

    let mut seq_a = vec![0i64; seq_len];
    let mut seq_b = vec![0i64; seq_len];
    let mut h_prev = vec![0i64; seq_len + 1];
    let mut h_curr = vec![0i64; seq_len + 1];
    let mut e_row = vec![-1_000_000i64; seq_len + 1];

    let mut rng: i64 = 192837465;
    let mut total_best: i64 = 0;
    let mut ck: i64 = 0;

    for _ in 0..n_pairs {
        for i in 0..seq_len {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let b = (rng >> 8) & 3;
            seq_a[i] = b;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            if (rng % 5) == 0 {
                seq_b[i] = (b + 1 + ((rng >> 4) % 3)) & 3;
            } else {
                seq_b[i] = b;
            }
        }
        h_prev.fill(0);
        e_row.fill(-1_000_000);

        let mut best_score: i64 = 0;
        let mut best_end_i: i64 = 0;
        let mut best_end_j: i64 = 0;

        for r in 1..=seq_len {
            let ai = seq_a[r - 1];
            h_curr[0] = 0;
            let mut f: i64 = -1_000_000;
            for c in 1..=seq_len {
                let sub = if ai == seq_b[c - 1] { match_s } else { mismatch_s };
                let ev = (h_prev[c] + gap_open).max(e_row[c] + gap_ext);
                e_row[c] = ev;
                f = (h_curr[c - 1] + gap_open).max(f + gap_ext);
                let mut hv = (h_prev[c - 1] + sub).max(ev).max(f);
                if hv < 0 {
                    hv = 0;
                }
                h_curr[c] = hv;
                if hv > best_score {
                    best_score = hv;
                    best_end_i = r as i64;
                    best_end_j = c as i64;
                }
            }
            h_prev.copy_from_slice(&h_curr);
        }
        total_best += best_score;
        ck = (ck * 31 + best_score * 17 + best_end_i * 7 + best_end_j) % mod_v;
    }
    println!("{total_best}\n{ck}");
}
