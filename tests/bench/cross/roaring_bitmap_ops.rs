const MOD_V: i64 = 1_000_000_007;
const NCHUNKS: usize = 64;
const WORDS: usize = 64;
const ARRAY_MAX: usize = 64;
const NMAPS: usize = 48;

fn bits_to_array(bpool: &[u64], boff: usize, arr: &mut [i64], aoff: usize) -> usize {
    let mut cnt = 0usize;
    let mut w = 0usize;
    while w < WORDS {
        let mut word = bpool[boff + w];
        while word != 0 {
            let tz = word.trailing_zeros() as usize;
            arr[aoff + cnt] = (w * 64 + tz) as i64;
            cnt += 1;
            word &= word - 1;
        }
        w += 1;
    }
    cnt
}

fn c_copy(kind: &mut [u8], alen: &mut [usize], arr: &mut [i64], bpool: &mut [u64], src: usize, dst: usize) {
    let k = kind[src];
    kind[dst] = k;
    alen[dst] = alen[src];
    let so = src * 64;
    let doff = dst * 64;
    if k == 1 {
        let n = alen[src];
        let mut i = 0usize;
        while i < n { arr[doff + i] = arr[so + i]; i += 1; }
    } else if k == 2 {
        let mut w = 0usize;
        while w < WORDS { bpool[doff + w] = bpool[so + w]; w += 1; }
    }
}

fn c_and(kind: &mut [u8], alen: &mut [usize], arr: &mut [i64], bpool: &mut [u64], ia: usize, ib: usize, dst: usize) {
    let ka = kind[ia];
    let kb = kind[ib];
    if ka == 0 || kb == 0 { kind[dst] = 0; alen[dst] = 0; return; }
    let ao_a = ia * 64;
    let ao_b = ib * 64;
    let ao_d = dst * 64;
    if ka == 1 && kb == 1 {
        let (la, lb) = (alen[ia], alen[ib]);
        let (mut i, mut j, mut n) = (0usize, 0usize, 0usize);
        while i < la && j < lb {
            let (va, vb) = (arr[ao_a + i], arr[ao_b + j]);
            if va < vb { i += 1; }
            else if va > vb { j += 1; }
            else { arr[ao_d + n] = va; n += 1; i += 1; j += 1; }
        }
        kind[dst] = if n == 0 { 0 } else { 1 };
        alen[dst] = n;
        return;
    }
    if ka == 1 && kb == 2 {
        let la = alen[ia];
        let (mut i, mut n) = (0usize, 0usize);
        while i < la {
            let v = arr[ao_a + i] as usize;
            if ((bpool[ao_b + (v >> 6)] >> (v & 63)) & 1) != 0 {
                arr[ao_d + n] = v as i64;
                n += 1;
            }
            i += 1;
        }
        kind[dst] = if n == 0 { 0 } else { 1 };
        alen[dst] = n;
        return;
    }
    if ka == 2 && kb == 1 {
        let lb = alen[ib];
        let (mut j, mut n) = (0usize, 0usize);
        while j < lb {
            let v = arr[ao_b + j] as usize;
            if ((bpool[ao_a + (v >> 6)] >> (v & 63)) & 1) != 0 {
                arr[ao_d + n] = v as i64;
                n += 1;
            }
            j += 1;
        }
        kind[dst] = if n == 0 { 0 } else { 1 };
        alen[dst] = n;
        return;
    }
    let mut card = 0usize;
    let mut w = 0usize;
    while w < WORDS {
        let val = bpool[ao_a + w] & bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += val.count_ones() as usize;
        w += 1;
    }
    if card == 0 { kind[dst] = 0; alen[dst] = 0; }
    else if card <= ARRAY_MAX { kind[dst] = 1; alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d); }
    else { kind[dst] = 2; alen[dst] = card; }
}

fn c_or(kind: &mut [u8], alen: &mut [usize], arr: &mut [i64], bpool: &mut [u64], ia: usize, ib: usize, dst: usize, tmp: &mut [i64]) {
    let ka = kind[ia];
    let kb = kind[ib];
    if ka == 0 { c_copy(kind, alen, arr, bpool, ib, dst); return; }
    if kb == 0 { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    let ao_a = ia * 64;
    let ao_b = ib * 64;
    let ao_d = dst * 64;
    if ka == 1 && kb == 1 {
        let (la, lb) = (alen[ia], alen[ib]);
        let (mut i, mut j, mut n) = (0usize, 0usize, 0usize);
        while i < la && j < lb {
            let (va, vb) = (arr[ao_a + i], arr[ao_b + j]);
            if va < vb { tmp[n] = va; n += 1; i += 1; }
            else if va > vb { tmp[n] = vb; n += 1; j += 1; }
            else { tmp[n] = va; n += 1; i += 1; j += 1; }
        }
        while i < la { tmp[n] = arr[ao_a + i]; n += 1; i += 1; }
        while j < lb { tmp[n] = arr[ao_b + j]; n += 1; j += 1; }
        if n <= ARRAY_MAX {
            kind[dst] = 1; alen[dst] = n;
            let mut t = 0usize; while t < n { arr[ao_d + t] = tmp[t]; t += 1; }
        } else {
            kind[dst] = 2; alen[dst] = n;
            let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = 0; w += 1; }
            let mut t = 0usize; while t < n { let v = tmp[t] as usize; bpool[ao_d + (v >> 6)] |= 1u64 << (v & 63); t += 1; }
        }
        return;
    }
    if ka == 1 && kb == 2 {
        let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = bpool[ao_b + w]; w += 1; }
        let la = alen[ia]; let mut i = 0usize;
        while i < la { let v = arr[ao_a + i] as usize; bpool[ao_d + (v >> 6)] |= 1u64 << (v & 63); i += 1; }
        let mut card = 0usize; w = 0; while w < WORDS { card += bpool[ao_d + w].count_ones() as usize; w += 1; }
        kind[dst] = 2; alen[dst] = card; return;
    }
    if ka == 2 && kb == 1 {
        let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = bpool[ao_a + w]; w += 1; }
        let lb = alen[ib]; let mut j = 0usize;
        while j < lb { let v = arr[ao_b + j] as usize; bpool[ao_d + (v >> 6)] |= 1u64 << (v & 63); j += 1; }
        let mut card = 0usize; w = 0; while w < WORDS { card += bpool[ao_d + w].count_ones() as usize; w += 1; }
        kind[dst] = 2; alen[dst] = card; return;
    }
    let mut card = 0usize;
    let mut w = 0usize;
    while w < WORDS {
        let val = bpool[ao_a + w] | bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += val.count_ones() as usize;
        w += 1;
    }
    kind[dst] = 2; alen[dst] = card;
}

fn c_andnot(kind: &mut [u8], alen: &mut [usize], arr: &mut [i64], bpool: &mut [u64], ia: usize, ib: usize, dst: usize) {
    let ka = kind[ia];
    let kb = kind[ib];
    if ka == 0 { kind[dst] = 0; alen[dst] = 0; return; }
    if kb == 0 { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    let ao_a = ia * 64;
    let ao_b = ib * 64;
    let ao_d = dst * 64;
    if ka == 1 && kb == 1 {
        let (la, lb) = (alen[ia], alen[ib]);
        let (mut i, mut j, mut n) = (0usize, 0usize, 0usize);
        while i < la && j < lb {
            let (va, vb) = (arr[ao_a + i], arr[ao_b + j]);
            if va < vb { arr[ao_d + n] = va; n += 1; i += 1; }
            else if va > vb { j += 1; }
            else { i += 1; j += 1; }
        }
        while i < la { arr[ao_d + n] = arr[ao_a + i]; n += 1; i += 1; }
        kind[dst] = if n == 0 { 0 } else { 1 };
        alen[dst] = n;
        return;
    }
    if ka == 1 && kb == 2 {
        let la = alen[ia];
        let (mut i, mut n) = (0usize, 0usize);
        while i < la {
            let v = arr[ao_a + i] as usize;
            if ((bpool[ao_b + (v >> 6)] >> (v & 63)) & 1) == 0 { arr[ao_d + n] = v as i64; n += 1; }
            i += 1;
        }
        kind[dst] = if n == 0 { 0 } else { 1 };
        alen[dst] = n;
        return;
    }
    let mut card = 0usize;
    if ka == 2 && kb == 1 {
        let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = bpool[ao_a + w]; w += 1; }
        let lb = alen[ib]; let mut j = 0usize;
        while j < lb { let v = arr[ao_b + j] as usize; bpool[ao_d + (v >> 6)] &= !(1u64 << (v & 63)); j += 1; }
        w = 0; while w < WORDS { card += bpool[ao_d + w].count_ones() as usize; w += 1; }
    } else {
        let mut w = 0usize;
        while w < WORDS {
            let val = bpool[ao_a + w] & !bpool[ao_b + w];
            bpool[ao_d + w] = val;
            card += val.count_ones() as usize;
            w += 1;
        }
    }
    if card == 0 { kind[dst] = 0; alen[dst] = 0; }
    else if card <= ARRAY_MAX { kind[dst] = 1; alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d); }
    else { kind[dst] = 2; alen[dst] = card; }
}

fn c_xor(kind: &mut [u8], alen: &mut [usize], arr: &mut [i64], bpool: &mut [u64], ia: usize, ib: usize, dst: usize, tmp: &mut [i64]) {
    let ka = kind[ia];
    let kb = kind[ib];
    if ka == 0 { c_copy(kind, alen, arr, bpool, ib, dst); return; }
    if kb == 0 { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    let ao_a = ia * 64;
    let ao_b = ib * 64;
    let ao_d = dst * 64;
    if ka == 1 && kb == 1 {
        let (la, lb) = (alen[ia], alen[ib]);
        let (mut i, mut j, mut n) = (0usize, 0usize, 0usize);
        while i < la && j < lb {
            let (va, vb) = (arr[ao_a + i], arr[ao_b + j]);
            if va < vb { tmp[n] = va; n += 1; i += 1; }
            else if va > vb { tmp[n] = vb; n += 1; j += 1; }
            else { i += 1; j += 1; }
        }
        while i < la { tmp[n] = arr[ao_a + i]; n += 1; i += 1; }
        while j < lb { tmp[n] = arr[ao_b + j]; n += 1; j += 1; }
        if n == 0 { kind[dst] = 0; alen[dst] = 0; }
        else if n <= ARRAY_MAX {
            kind[dst] = 1; alen[dst] = n;
            let mut t = 0usize; while t < n { arr[ao_d + t] = tmp[t]; t += 1; }
        } else {
            kind[dst] = 2; alen[dst] = n;
            let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = 0; w += 1; }
            let mut t = 0usize; while t < n { let v = tmp[t] as usize; bpool[ao_d + (v >> 6)] |= 1u64 << (v & 63); t += 1; }
        }
        return;
    }
    if ka == 1 && kb == 2 {
        let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = bpool[ao_b + w]; w += 1; }
        let la = alen[ia]; let mut i = 0usize;
        while i < la { let v = arr[ao_a + i] as usize; bpool[ao_d + (v >> 6)] ^= 1u64 << (v & 63); i += 1; }
    } else if ka == 2 && kb == 1 {
        let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = bpool[ao_a + w]; w += 1; }
        let lb = alen[ib]; let mut j = 0usize;
        while j < lb { let v = arr[ao_b + j] as usize; bpool[ao_d + (v >> 6)] ^= 1u64 << (v & 63); j += 1; }
    } else {
        let mut w = 0usize; while w < WORDS { bpool[ao_d + w] = bpool[ao_a + w] ^ bpool[ao_b + w]; w += 1; }
    }
    let mut card = 0usize;
    let mut w = 0usize;
    while w < WORDS { card += bpool[ao_d + w].count_ones() as usize; w += 1; }
    if card == 0 { kind[dst] = 0; alen[dst] = 0; }
    else if card <= ARRAY_MAX { kind[dst] = 1; alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d); }
    else { kind[dst] = 2; alen[dst] = card; }
}

fn c_rank(kind: &[u8], alen: &[usize], arr: &[i64], bpool: &[u64], idx: usize, limit: i64) -> i64 {
    let k = kind[idx];
    if k == 0 { return 0; }
    let off = idx * 64;
    if k == 1 {
        let (mut lo, mut hi) = (0usize, alen[idx]);
        while lo < hi {
            let mid = (lo + hi) >> 1;
            if arr[off + mid] <= limit { lo = mid + 1; } else { hi = mid; }
        }
        return lo as i64;
    }
    let full_w = (limit >> 6) as usize;
    let rem = (limit & 63) as u32;
    let mut r = 0i64;
    let mut w = 0usize;
    while w < full_w { r += bpool[off + w].count_ones() as i64; w += 1; }
    let mask = if rem == 63 { u64::MAX } else { (1u64 << (rem + 1)) - 1 };
    r += (bpool[off + full_w] & mask).count_ones() as i64;
    r
}

fn main() {
    let n_slots = NMAPS * NCHUNKS + 2;
    let res1 = NMAPS * NCHUNKS;
    let res2 = res1 + 1;

    let mut kind = vec![0u8; n_slots];
    let mut alen = vec![0usize; n_slots];
    let mut arr = vec![0i64; n_slots * 64];
    let mut bpool = vec![0u64; n_slots * 64];
    let mut tmp = [0i64; 128];

    let mut rng: i64 = 76543219;
    let mut bi = 0usize;
    while bi < NMAPS {
        let mut c = 0usize;
        while c < NCHUNKS {
            let slot = bi * NCHUNKS + c;
            let soff = slot * 64;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let mode = ((bi as i64) + (c as i64) + (rng >> 12)) % 5;
            if mode == 0 {
                kind[slot] = 0; alen[slot] = 0;
            } else if mode == 1 || mode == 2 {
                let cnt = 12 + ((rng >> 4) % 45);
                let mut k = 0i64;
                while k < cnt {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    let v = ((rng >> 8) & 4095) as usize;
                    bpool[soff + (v >> 6)] |= 1u64 << (v & 63);
                    k += 1;
                }
                kind[slot] = 1;
                alen[slot] = bits_to_array(&bpool, soff, &mut arr, soff);
            } else {
                let cnt = 180 + ((rng >> 4) % 1020);
                let mut card = 0usize;
                let mut k = 0i64;
                while k < cnt {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    let v = ((rng >> 8) & 4095) as usize;
                    let w = v >> 6;
                    let m = 1u64 << (v & 63);
                    if (bpool[soff + w] & m) == 0 { bpool[soff + w] |= m; card += 1; }
                    k += 1;
                }
                if card <= ARRAY_MAX {
                    kind[slot] = 1; alen[slot] = bits_to_array(&bpool, soff, &mut arr, soff);
                } else {
                    kind[slot] = 2; alen[slot] = card;
                }
            }
            c += 1;
        }
        bi += 1;
    }

    let mut total_card = 0i64;
    let mut ck = 0i64;
    let mut q = 0usize;
    while q < 600 {
        let a = (q * 7 + 3) % NMAPS;
        let b = (q * 13 + 11) % NMAPS;
        let c_idx = (q * 19 + 5) % NMAPS;
        let op = q & 3;
        let limit_val = ((q as i64) * 4093 + 127) & 4095;
        let (mut q_card, mut q_rank, mut q_kinds) = (0i64, 0i64, 0i64);
        let mut ch = 0usize;
        while ch < NCHUNKS {
            let sa = a * NCHUNKS + ch;
            let sb = b * NCHUNKS + ch;
            if op == 0 { c_and(&mut kind, &mut alen, &mut arr, &mut bpool, sa, sb, res1); }
            else if op == 1 { c_or(&mut kind, &mut alen, &mut arr, &mut bpool, sa, sb, res1, &mut tmp); }
            else if op == 2 { c_andnot(&mut kind, &mut alen, &mut arr, &mut bpool, sa, sb, res1); }
            else { c_xor(&mut kind, &mut alen, &mut arr, &mut bpool, sa, sb, res1, &mut tmp); }
            let mut out_slot = res1;
            if (q & 1) == 0 {
                let sc = c_idx * NCHUNKS + ch;
                c_and(&mut kind, &mut alen, &mut arr, &mut bpool, res1, sc, res2);
                out_slot = res2;
            }
            q_card += alen[out_slot] as i64;
            q_rank += c_rank(&kind, &alen, &arr, &bpool, out_slot, limit_val);
            q_kinds = (q_kinds * 3 + (kind[out_slot] as i64)) % 997;
            ch += 1;
        }
        total_card += q_card;
        ck = (ck * 31 + q_card * 17 + q_rank * 7 + q_kinds) % MOD_V;
        q += 1;
    }
    println!("{}\n{}", total_card, ck);
}
