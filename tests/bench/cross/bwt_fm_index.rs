fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n = 16384;
    let n_occ = (n / 64) + 1;
    let n_queries = 40000;

    let mut text = vec![0usize; n];
    let mut rng: i64 = 112233445;
    for i in 0..n - 1 {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        if (i & 31) < 16 {
            text[i] = 1 + ((((i as i64 >> 1) + (rng & 1)) & 3) as usize);
        } else {
            text[i] = 1 + (((rng >> 8) & 3) as usize);
        }
    }
    text[n - 1] = 0;

    let mut sa: Vec<usize> = (0..n).collect();
    let mut rk: Vec<usize> = text.clone();
    let mut tmp_sa = vec![0usize; n];
    let mut tmp_rk = vec![0usize; n];
    let mut cnt = vec![0usize; n];

    let mut k = 1usize;
    let mut alpha = 5usize;
    while k < n {
        let mut p = 0;
        for i in (n - k)..n {
            tmp_sa[p] = i;
            p += 1;
        }
        for i in 0..n {
            if sa[i] >= k {
                tmp_sa[p] = sa[i] - k;
                p += 1;
            }
        }
        cnt[..alpha].fill(0);
        for i in 0..n {
            cnt[rk[tmp_sa[i]]] += 1;
        }
        for i in 1..alpha {
            cnt[i] += cnt[i - 1];
        }
        for i in (0..n).rev() {
            let s = tmp_sa[i];
            let c = rk[s];
            cnt[c] -= 1;
            sa[cnt[c]] = s;
        }
        tmp_rk[sa[0]] = 0;
        let mut classes = 1usize;
        for i in 1..n {
            let cur = sa[i];
            let prev = sa[i - 1];
            let cur2 = if cur + k < n { rk[cur + k] as i32 } else { -1 };
            let prev2 = if prev + k < n { rk[prev + k] as i32 } else { -1 };
            if rk[cur] != rk[prev] || cur2 != prev2 {
                classes += 1;
            }
            tmp_rk[cur] = classes - 1;
        }
        rk.copy_from_slice(&tmp_rk);
        alpha = classes;
        if alpha == n {
            break;
        }
        k *= 2;
    }

    let mut bwt = vec![0usize; n];
    let mut c_tbl = [0usize; 6];
    for i in 0..n {
        let s = sa[i];
        let ch = if s == 0 { text[n - 1] } else { text[s - 1] };
        bwt[i] = ch;
        c_tbl[ch + 1] += 1;
    }
    for i in 1..6 {
        c_tbl[i] += c_tbl[i - 1];
    }

    let mut occ = vec![0usize; n_occ * 5];
    let mut running = [0usize; 5];
    for i in 0..n {
        if (i & 63) == 0 {
            let blk = (i >> 6) * 5;
            occ[blk..blk + 5].copy_from_slice(&running);
        }
        running[bwt[i]] += 1;
    }
    let blk_end = (n >> 6) * 5;
    occ[blk_end..blk_end + 5].copy_from_slice(&running);

    let mut pat = [0usize; 16];
    let mut total_matches: i64 = 0;
    let mut ck: i64 = 0;

    for qi in 0..n_queries {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let plen = 8 + (((rng >> 8) % 9) as usize);
        if (qi & 3) != 0 {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let start = (rng % ((n - 1 - plen) as i64)) as usize;
            pat[..plen].copy_from_slice(&text[start..start + plen]);
            if (qi & 7) == 0 {
                pat[plen / 2] = 1 + ((pat[plen / 2] + 1) & 3);
            }
        } else {
            for item in pat[..plen].iter_mut() {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                *item = 1 + (((rng >> 8) & 3) as usize);
            }
        }

        let mut lo = 0usize;
        let mut hi = n;
        let mut pi = plen;
        while pi > 0 && lo < hi {
            pi -= 1;
            let ch = pat[pi];
            let mut cnt_l = occ[(lo >> 6) * 5 + ch];
            for &b in &bwt[(lo & !63)..lo] {
                if b == ch {
                    cnt_l += 1;
                }
            }
            let mut cnt_h = occ[(hi >> 6) * 5 + ch];
            for &b in &bwt[(hi & !63)..hi] {
                if b == ch {
                    cnt_h += 1;
                }
            }
            lo = c_tbl[ch] + cnt_l;
            hi = c_tbl[ch] + cnt_h;
        }
        let matches = (hi - lo) as i64;
        if matches > 0 {
            total_matches += matches;
            ck = (ck * 31 + matches * 17 + sa[lo] as i64) % mod_v;
        } else {
            ck = (ck * 31 + 1) % mod_v;
        }
    }
    println!("{total_matches}\n{ck}");
}
