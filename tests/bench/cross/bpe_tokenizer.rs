fn main() {
    const MOD_V: i64 = 1000000007;
    const N_RULES: usize = 64;
    const VOCAB: usize = 256 + N_RULES;

    let mut left_tok = [0i64; N_RULES];
    let mut right_tok = [0i64; N_RULES];
    let seeds_l: [i64; 32] = [116, 101, 105, 97, 111, 114, 101, 115, 116, 97, 105, 111, 100, 110, 108, 99, 112, 109, 102, 103, 117, 118, 119, 121, 32, 44, 46, 58, 48, 49, 50, 61];
    let seeds_r: [i64; 32] = [104, 32, 110, 110, 110, 101, 114, 32, 105, 116, 115, 114, 32, 100, 101, 111, 114, 97, 111, 101, 115, 101, 104, 32, 116, 32, 32, 32, 48, 48, 48, 32];

    let mut pair_rank = vec![-1i64; VOCAB * VOCAB];
    let mut rng: i64 = 13572468;
    for i in 0..N_RULES {
        let mut l: i64;
        let mut r: i64;
        if i < 32 {
            l = seeds_l[i];
            r = seeds_r[i];
        } else {
            let ii = i as i64;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            l = 256 + (rng % ii);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            if (rng & 1) == 0 {
                r = 97 + ((rng >> 4) % 26);
            } else {
                r = 256 + ((rng >> 4) % ii);
            }
        }
        while pair_rank[(l as usize) * VOCAB + (r as usize)] != -1 {
            r = (r + 1) % (256 + i as i64);
            if r < 32 {
                r = 32;
            }
        }
        left_tok[i] = l;
        right_tok[i] = r;
        pair_rank[(l as usize) * VOCAB + (r as usize)] = i as i64;
    }

    const N_BYTES: usize = 2048;
    let words = b"the internet and one resting for compiler data : 001020, state. ";
    let mut corpus = vec![0i64; N_BYTES];
    for i in 0..N_BYTES {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        if (rng % 5) != 0 {
            corpus[i] = words[i & 63] as i64;
        } else {
            corpus[i] = 97 + ((rng >> 8) % 26);
        }
    }

    let mut buf = vec![0i64; N_BYTES];
    let mut next_buf = vec![0i64; N_BYTES];
    let mut dec = vec![0i64; N_BYTES];
    let mut stk = vec![0i64; N_BYTES];

    let mut total_tokens: i64 = 0;
    let mut ck: i64 = 0;
    for rep in 0..120i64 {
        for i in 0..N_BYTES {
            let mut b = corpus[(i + (rep as usize) * 17) & (N_BYTES - 1)];
            if (i & 31) == 0 {
                b = 97 + ((b + rep) % 26);
            }
            buf[i] = b;
        }
        let mut blen = N_BYTES;
        while blen >= 2 {
            let mut best_rank: i64 = 999999;
            let mut best_l: i64 = -1;
            let mut best_r: i64 = -1;
            for i in 0..(blen - 1) {
                let rk = pair_rank[(buf[i] as usize) * VOCAB + (buf[i + 1] as usize)];
                if rk >= 0 && rk < best_rank {
                    best_rank = rk;
                    best_l = buf[i];
                    best_r = buf[i + 1];
                }
            }
            if best_rank == 999999 {
                break;
            }
            let merged = 256 + best_rank;
            let mut nlen = 0usize;
            let mut i = 0usize;
            while i < blen {
                if i + 1 < blen && buf[i] == best_l && buf[i + 1] == best_r {
                    next_buf[nlen] = merged;
                    nlen += 1;
                    i += 2;
                } else {
                    next_buf[nlen] = buf[i];
                    nlen += 1;
                    i += 1;
                }
            }
            buf[..nlen].copy_from_slice(&next_buf[..nlen]);
            blen = nlen;
        }

        total_tokens += blen as i64;
        let mut dlen = 0usize;
        for i in 0..blen {
            let mut sp = 1usize;
            stk[0] = buf[i];
            while sp > 0 {
                sp -= 1;
                let t = stk[sp];
                if t < 256 {
                    dec[dlen] = t;
                    dlen += 1;
                } else {
                    let ri = (t - 256) as usize;
                    stk[sp] = right_tok[ri];
                    stk[sp + 1] = left_tok[ri];
                    sp += 2;
                }
            }
        }
        assert_eq!(dlen, N_BYTES);
        for i in 0..N_BYTES {
            let mut orig = corpus[(i + (rep as usize) * 17) & (N_BYTES - 1)];
            if (i & 31) == 0 {
                orig = 97 + ((orig + rep) % 26);
            }
            assert_eq!(dec[i], orig);
        }
        let mut h = blen as i64;
        for i in 0..blen {
            h = (h * 131 + buf[i]) % MOD_V;
        }
        ck = (ck * 31 + h) % MOD_V;
    }

    println!("{}\n{}", total_tokens, ck);
}
