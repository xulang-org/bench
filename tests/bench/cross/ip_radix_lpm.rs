fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n_prefixes = 16384;
    let n_lookups = 400000;
    let max_nodes = 262144;

    let mut ch0 = vec![-1i32; max_nodes];
    let mut ch1 = vec![-1i32; max_nodes];
    let mut nhop = vec![-1i32; max_nodes];
    let mut n_nodes: i32 = 1;
    let mut rng: i64 = 77553311;

    for pi in 0..n_prefixes {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let hi = rng & 65535;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let lo = rng & 65535;
        let ip = (hi << 16) | lo;
        let plen = 8 + ((rng >> 16) % 25) as usize;
        let hop = (1 + (pi & 1023)) as i32;
        let mut cur = 0usize;
        let limit = 32 - plen;
        for b in (limit..32).rev() {
            if ((ip >> b) & 1) == 0 {
                if ch0[cur] == -1 {
                    ch0[cur] = n_nodes;
                    n_nodes += 1;
                }
                cur = ch0[cur] as usize;
            } else {
                if ch1[cur] == -1 {
                    ch1[cur] = n_nodes;
                    n_nodes += 1;
                }
                cur = ch1[cur] as usize;
            }
        }
        nhop[cur] = hop;
    }

    let mut matched: i64 = 0;
    let mut ck: i64 = 0;
    for li in 0..n_lookups {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let hi = rng & 65535;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let lo = rng & 65535;
        let ip = (hi << 16) | lo;
        if (li % 100) == 0 {
            let plen = 12 + ((rng >> 16) % 17) as usize;
            let hop = (1025 + ((li / 100) & 511)) as i32;
            let mut cur = 0usize;
            let limit = 32 - plen;
            for b in (limit..32).rev() {
                if ((ip >> b) & 1) == 0 {
                    if ch0[cur] == -1 {
                        ch0[cur] = n_nodes;
                        n_nodes += 1;
                    }
                    cur = ch0[cur] as usize;
                } else {
                    if ch1[cur] == -1 {
                        ch1[cur] = n_nodes;
                        n_nodes += 1;
                    }
                    cur = ch1[cur] as usize;
                }
            }
            nhop[cur] = hop;
        }
        let mut cur: i32 = 0;
        let mut best_hop: i32 = -1;
        for b in (0..32).rev() {
            if cur == -1 {
                break;
            }
            let cu = cur as usize;
            if nhop[cu] != -1 {
                best_hop = nhop[cu];
            }
            cur = if ((ip >> b) & 1) == 0 { ch0[cu] } else { ch1[cu] };
        }
        if cur != -1 && nhop[cur as usize] != -1 {
            best_hop = nhop[cur as usize];
        }
        if best_hop != -1 {
            matched += 1;
            ck = (ck * 31 + best_hop as i64) % mod_v;
        }
    }
    println!("{matched}\n{ck}");
}
