fn poly_exp(x: f64) -> f64 {
    let mut cx = x;
    if cx < -20.0 { cx = -20.0; }
    if cx > 0.0 { cx = 0.0; }
    let ln2 = 0.6931471805599453;
    let inv_ln2 = 1.4426950408889634;
    let mut k = (cx * inv_ln2 + 0.5).floor() as i64;
    let r = cx - (k as f64) * ln2;
    let mut p = 1.0 / 5040.0;
    p = 1.0 / 720.0 + r * p;
    p = 1.0 / 120.0 + r * p;
    p = 1.0 / 24.0 + r * p;
    p = 1.0 / 6.0 + r * p;
    p = 0.5 + r * p;
    p = 1.0 + r * p;
    p = 1.0 + r * p;
    while k < 0 {
        p *= 0.5;
        k += 1;
    }
    p
}

fn poly_sin(angle: f64) -> f64 {
    let two_pi = 6.283185307179586;
    let pi = 3.141592653589793;
    let half_pi = 1.5707963267948966;
    let mut x = angle - two_pi * (angle / two_pi).floor();
    if x > pi { x -= two_pi; }
    if x > half_pi { x = pi - x; } else if x < -half_pi { x = -pi - x; }
    let x2 = x * x;
    x * (1.0 - x2 * (1.0 / 6.0 - x2 * (1.0 / 120.0 - x2 * (1.0 / 5040.0 - x2 * (1.0 / 362880.0 - x2 / 39916800.0)))))
}

fn poly_cos(angle: f64) -> f64 {
    poly_sin(angle + 1.5707963267948966)
}

fn rmsnorm(out: &mut [f64], x: &[f64], w: &[f64], w_off: usize, n: usize) {
    let mut ss = 0.0;
    for i in 0..n {
        let v = x[i];
        ss += v * v;
    }
    let inv = 1.0 / (ss / (n as f64) + 1.0e-5).sqrt();
    for i in 0..n {
        out[i] = x[i] * inv * w[w_off + i];
    }
}

fn q8_gemv(out: &mut [f64], x: &[f64], qw: &[i64], qs: &[f64], w_off: usize, s_off: usize, rows: usize, cols: usize) {
    let gs = 16usize;
    let g_per_row = cols / gs;
    for r in 0..rows {
        let mut acc = 0.0;
        let row_w = w_off + r * cols;
        let row_s = s_off + r * g_per_row;
        for g in 0..g_per_row {
            let base = row_w + g * gs;
            let mut dot = 0.0;
            for k in 0..gs {
                dot += (qw[base + k] as f64) * x[g * gs + k];
            }
            acc += dot * qs[row_s + g];
        }
        out[r] = acc;
    }
}

fn main() {
    let dim = 64usize;
    let hidden = 128usize;
    let n_heads = 4usize;
    let head_dim = 16usize;
    let seq_len = 32usize;
    let layers = 2usize;
    let vocab = 64usize;
    let gs = 16usize;

    let mut rng: i64 = 20261205;
    let mut tok_emb = vec![0.0; vocab * dim];
    for i in 0..tok_emb.len() {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        tok_emb[i] = ((rng % 201) - 100) as f64 / 1000.0;
    }
    let mut rms_w = vec![0.0; (layers * 2 + 1) * dim];
    for i in 0..rms_w.len() {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        rms_w[i] = 0.8 + (rng % 41) as f64 / 100.0;
    }
    let layer_w_elems = 4 * dim * dim + 3 * hidden * dim;
    let total_w = layers * layer_w_elems + vocab * dim;
    let total_s = total_w / gs;
    let mut qw = vec![0i64; total_w];
    for i in 0..total_w {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        qw[i] = (rng & 127) - 64;
    }
    let mut qs = vec![0.0; total_s];
    for i in 0..total_s {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        qs[i] = (0.5 + (rng % 51) as f64 / 100.0) / 512.0;
    }

    let half_hd = head_dim / 2;
    let mut rope_cos = vec![0.0; seq_len * half_hd];
    let mut rope_sin = vec![0.0; seq_len * half_hd];
    for pos in 0..seq_len {
        for j in 0..half_hd {
            let theta = (pos as f64) / ((1i64 << j) as f64);
            rope_cos[pos * half_hd + j] = poly_cos(theta);
            rope_sin[pos * half_hd + j] = poly_sin(theta);
        }
    }

    let mut x = vec![0.0; dim];
    let mut xb = vec![0.0; dim];
    let mut xb2 = vec![0.0; dim];
    let mut q = vec![0.0; dim];
    let mut k = vec![0.0; dim];
    let mut v = vec![0.0; dim];
    let mut att = vec![0.0; seq_len];
    let mut hb = vec![0.0; hidden];
    let mut hb2 = vec![0.0; hidden];
    let mut logits = vec![0.0; vocab];
    let mut k_cache = vec![0.0; layers * seq_len * dim];
    let mut v_cache = vec![0.0; layers * seq_len * dim];

    let mut argmax_sum: i64 = 0;
    let mut logit_sum = 0.0;
    let mut token = 7usize;
    let inv_sqrt_hd = 1.0 / (head_dim as f64).sqrt();

    for seq_rep in 0..16usize {
        token = (token + seq_rep * 5 + 3) % vocab;
        for pos in 0..seq_len {
            x.copy_from_slice(&tok_emb[token * dim..(token + 1) * dim]);
            for l in 0..layers {
                let lw_base = l * layer_w_elems;
                let rm_att_off = l * 2 * dim;
                let rm_ffn_off = rm_att_off + dim;
                rmsnorm(&mut xb, &x, &rms_w, rm_att_off, dim);

                let wq_off = lw_base;
                let wk_off = wq_off + dim * dim;
                let wv_off = wk_off + dim * dim;
                let wo_off = wv_off + dim * dim;
                let w1_off = wo_off + dim * dim;
                let w2_off = w1_off + hidden * dim;
                let w3_off = w2_off + dim * hidden;

                q8_gemv(&mut q, &xb, &qw, &qs, wq_off, wq_off / gs, dim, dim);
                q8_gemv(&mut k, &xb, &qw, &qs, wk_off, wk_off / gs, dim, dim);
                q8_gemv(&mut v, &xb, &qw, &qs, wv_off, wv_off / gs, dim, dim);

                for h in 0..n_heads {
                    let base_h = h * head_dim;
                    for j in 0..half_hd {
                        let cr = rope_cos[pos * half_hd + j];
                        let sr = rope_sin[pos * half_hd + j];
                        let i0 = base_h + 2 * j;
                        let i1 = i0 + 1;
                        let (q0, q1) = (q[i0], q[i1]);
                        q[i0] = q0 * cr - q1 * sr;
                        q[i1] = q0 * sr + q1 * cr;
                        let (k0, k1) = (k[i0], k[i1]);
                        k[i0] = k0 * cr - k1 * sr;
                        k[i1] = k0 * sr + k1 * cr;
                    }
                }

                let kv_off = (l * seq_len + pos) * dim;
                k_cache[kv_off..kv_off + dim].copy_from_slice(&k);
                v_cache[kv_off..kv_off + dim].copy_from_slice(&v);

                for h in 0..n_heads {
                    let base_h = h * head_dim;
                    let mut max_a = -1.0e9;
                    for t in 0..=pos {
                        let tk_off = (l * seq_len + t) * dim + base_h;
                        let mut dot = 0.0;
                        for d in 0..head_dim {
                            dot += q[base_h + d] * k_cache[tk_off + d];
                        }
                        let sc = dot * inv_sqrt_hd;
                        att[t] = sc;
                        if sc > max_a { max_a = sc; }
                    }
                    let mut esum = 0.0;
                    for t in 0..=pos {
                        let ev = poly_exp(att[t] - max_a);
                        att[t] = ev;
                        esum += ev;
                    }
                    let inv_esum = 1.0 / esum;
                    for d in 0..head_dim {
                        let mut wsum = 0.0;
                        for t in 0..=pos {
                            let tv_off = (l * seq_len + t) * dim + base_h;
                            wsum += (att[t] * inv_esum) * v_cache[tv_off + d];
                        }
                        xb[base_h + d] = wsum;
                    }
                }

                q8_gemv(&mut xb2, &xb, &qw, &qs, wo_off, wo_off / gs, dim, dim);
                for i in 0..dim { x[i] += xb2[i]; }

                rmsnorm(&mut xb, &x, &rms_w, rm_ffn_off, dim);
                q8_gemv(&mut hb, &xb, &qw, &qs, w1_off, w1_off / gs, hidden, dim);
                q8_gemv(&mut hb2, &xb, &qw, &qs, w3_off, w3_off / gs, hidden, dim);
                for i in 0..hidden {
                    let v1 = hb[i];
                    let sig = 0.5 + 0.5 * v1 / (1.0 + v1.abs());
                    hb[i] = (v1 * sig) * hb2[i];
                }
                q8_gemv(&mut xb2, &hb, &qw, &qs, w2_off, w2_off / gs, dim, hidden);
                for i in 0..dim { x[i] += xb2[i]; }
            }

            rmsnorm(&mut xb, &x, &rms_w, layers * 2 * dim, dim);
            let cls_off = layers * layer_w_elems;
            q8_gemv(&mut logits, &xb, &qw, &qs, cls_off, cls_off / gs, vocab, dim);
            let mut best_id = 0usize;
            let mut best_val = logits[0];
            for i in 1..vocab {
                if logits[i] > best_val {
                    best_val = logits[i];
                    best_id = i;
                }
            }
            argmax_sum += best_id as i64;
            logit_sum += best_val.abs();
            token = (best_id + pos + 1) % vocab;
        }
    }

    println!("{}\n{}", argmax_sum, (logit_sum * 1000.0 + 0.5).floor() as i64);
}
