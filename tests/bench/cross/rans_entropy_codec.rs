fn main() {
    const MOD_V: i64 = 1_000_000_007;
    const PROB_BITS: u32 = 12;
    const PROB_SCALE: i64 = 4096;
    const RANS_L: i64 = 8_388_608;
    const NSYM: usize = 64;

    let mut raw_w = [0i64; NSYM];
    let mut freq = [0i64; NSYM];
    let mut cdf = [0i64; NSYM + 1];
    let mut sym_lut = [0usize; 4096];

    let mut raw_sum: i64 = 0;
    let mut s: usize = 0;
    while s < NSYM {
        let w = (6400 / ((s as i64) + 4)) + 1;
        raw_w[s] = w;
        raw_sum += w;
        s += 1;
    }
    let mut used: i64 = 0;
    s = 0;
    while s < NSYM {
        let mut f = (raw_w[s] * PROB_SCALE) / raw_sum;
        if f < 1 { f = 1; }
        freq[s] = f;
        used += f;
        s += 1;
    }
    freq[0] += PROB_SCALE - used;

    cdf[0] = 0;
    s = 0;
    while s < NSYM {
        let c0 = cdf[s] as usize;
        let c1 = (cdf[s] + freq[s]) as usize;
        cdf[s + 1] = c1 as i64;
        let mut k = c0;
        while k < c1 {
            sym_lut[k] = s;
            k += 1;
        }
        s += 1;
    }

    let n: usize = 65536;
    let rounds: i64 = 20;
    let mut src = vec![0usize; n];
    let mut dec = vec![0usize; n];
    let mut out_bytes = vec![0u8; n * 2 + 16];

    let mut rng: i64 = 42198765;
    let mut total_compressed: i64 = 0;
    let mut ck: i64 = 0;
    let mut r: i64 = 0;
    while r < rounds {
        let mut i: usize = 0;
        while i < n {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let slot = ((rng >> 10) & 4095) as usize;
            if (i & 31) == 0 {
                src[i] = ((slot as i64 + r) & 63) as usize;
            } else {
                src[i] = sym_lut[slot];
            }
            i += 1;
        }

        let mut state: i64 = RANS_L;
        let mut out_len: usize = 0;
        let mut ib: i64 = (n as i64) - 1;
        while ib >= 0 {
            let sym = src[ib as usize];
            let fs = freq[sym];
            let x_max = ((RANS_L >> PROB_BITS) << 8) * fs;
            while state >= x_max {
                out_bytes[out_len] = (state & 255) as u8;
                out_len += 1;
                state >>= 8;
            }
            state = (state / fs) * PROB_SCALE + cdf[sym] + (state % fs);
            ib -= 1;
        }
        let mut fb = 0;
        while fb < 4 {
            out_bytes[out_len] = (state & 255) as u8;
            out_len += 1;
            state >>= 8;
            fb += 1;
        }
        total_compressed += out_len as i64;

        let mut pos = out_len;
        pos -= 1; let b3 = out_bytes[pos] as i64;
        pos -= 1; let b2 = out_bytes[pos] as i64;
        pos -= 1; let b1 = out_bytes[pos] as i64;
        pos -= 1; let b0 = out_bytes[pos] as i64;
        let mut dstate = (b3 << 24) | (b2 << 16) | (b1 << 8) | b0;

        let mut round_ck: i64 = 0;
        i = 0;
        while i < n {
            let slot = (dstate & 4095) as usize;
            let sym = sym_lut[slot];
            dec[i] = sym;
            dstate = freq[sym] * (dstate >> PROB_BITS) + (slot as i64) - cdf[sym];
            while dstate < RANS_L {
                pos -= 1;
                dstate = (dstate << 8) | (out_bytes[pos] as i64);
            }
            if sym != src[i] { std::process::exit(2); }
            round_ck = (round_ck * 31 + (sym as i64) + 1) % MOD_V;
            i += 1;
        }
        if pos != 0 || dstate != RANS_L { std::process::exit(3); }
        ck = (ck * 131 + round_ck + (out_len as i64)) % MOD_V;
        r += 1;
    }

    println!("{}\n{}", total_compressed, ck);
}
