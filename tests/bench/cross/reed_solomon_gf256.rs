fn main() {
    let mod_v: i64 = 1_000_000_007;
    let k = 10usize;
    let n = 14usize;
    let shard_sz = 2048usize;
    let n_stripes = 64usize;

    let mut gf_exp = [0usize; 512];
    let mut gf_log = [0usize; 256];
    let mut x = 1usize;
    for i in 0..255 {
        gf_exp[i] = x;
        gf_exp[i + 255] = x;
        gf_log[x] = i;
        x <<= 1;
        if x >= 256 {
            x ^= 285;
        }
    }
    let gf_mul = |a: usize, b: usize| -> usize {
        if a == 0 || b == 0 {
            0
        } else {
            gf_exp[gf_log[a] + gf_log[b]]
        }
    };

    let mut enc_mat = vec![0usize; n * k];
    for r in 0..k {
        enc_mat[r * k + r] = 1;
    }
    for r in 0..4 {
        for c in 0..k {
            enc_mat[(k + r) * k + c] = gf_exp[255 - gf_log[r ^ (4 + c)]];
        }
    }

    let mut data = vec![0u8; k * shard_sz];
    let mut shards = vec![0u8; n * shard_sz];
    let mut rec = vec![0u8; k * shard_sz];
    let mut sub_mat = vec![0usize; k * k];
    let mut inv_mat = vec![0usize; k * k];
    let mut surv = [0usize; 10];

    let mut rng: i64 = 246813579;
    let mut reconstructed_bytes: i64 = 0;
    let mut ck: i64 = 0;

    for stripe in 0..n_stripes {
        for i in 0..k * shard_sz {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let v = ((rng >> 8) & 255) as u8;
            data[i] = v;
            shards[i] = v;
        }
        for p in 0..4 {
            let dst_off = (k + p) * shard_sz;
            shards[dst_off..dst_off + shard_sz].fill(0);
            for c in 0..k {
                let coef = enc_mat[(k + p) * k + c];
                if coef != 0 {
                    let lc = gf_log[coef];
                    let src_off = c * shard_sz;
                    for i in 0..shard_sz {
                        let d = data[src_off + i] as usize;
                        if d != 0 {
                            shards[dst_off + i] ^= gf_exp[lc + gf_log[d]] as u8;
                        }
                    }
                }
            }
        }
        let drop_start = (stripe * 3) % n;
        let mut is_drop = [false; 14];
        for d in 0..4 {
            is_drop[(drop_start + d) % n] = true;
        }
        let mut si = 0;
        for (i, &dr) in is_drop.iter().enumerate() {
            if !dr {
                surv[si] = i;
                si += 1;
            }
        }
        for r in 0..k {
            let sr = surv[r];
            for c in 0..k {
                sub_mat[r * k + c] = enc_mat[sr * k + c];
                inv_mat[r * k + c] = if r == c { 1 } else { 0 };
            }
        }
        for col in 0..k {
            let mut piv = col;
            while piv < k && sub_mat[piv * k + col] == 0 {
                piv += 1;
            }
            if piv != col {
                for c in 0..k {
                    sub_mat.swap(col * k + c, piv * k + c);
                    inv_mat.swap(col * k + c, piv * k + c);
                }
            }
            let inv_p = gf_exp[255 - gf_log[sub_mat[col * k + col]]];
            for c in 0..k {
                sub_mat[col * k + c] = gf_mul(sub_mat[col * k + c], inv_p);
                inv_mat[col * k + c] = gf_mul(inv_mat[col * k + c], inv_p);
            }
            for r in 0..k {
                if r != col && sub_mat[r * k + col] != 0 {
                    let fac = sub_mat[r * k + col];
                    for c in 0..k {
                        sub_mat[r * k + c] ^= gf_mul(fac, sub_mat[col * k + c]);
                        inv_mat[r * k + c] ^= gf_mul(fac, inv_mat[col * k + c]);
                    }
                }
            }
        }
        for r in 0..k {
            let dst_off = r * shard_sz;
            rec[dst_off..dst_off + shard_sz].fill(0);
            for c in 0..k {
                let coef = inv_mat[r * k + c];
                if coef != 0 {
                    let lc = gf_log[coef];
                    let src_off = surv[c] * shard_sz;
                    for i in 0..shard_sz {
                        let sv = shards[src_off + i] as usize;
                        if sv != 0 {
                            rec[dst_off + i] ^= gf_exp[lc + gf_log[sv]] as u8;
                        }
                    }
                }
            }
        }
        let mut h: i64 = 0;
        for i in 0..k * shard_sz {
            if rec[i] != data[i] {
                println!("-1");
                return;
            }
            if (i & 31) == 0 {
                h = (h * 131 + rec[i] as i64) % mod_v;
            }
        }
        reconstructed_bytes += (k * shard_sz) as i64;
        ck = (ck * 31 + h) % mod_v;
    }
    println!("{reconstructed_bytes}\n{ck}");
}
