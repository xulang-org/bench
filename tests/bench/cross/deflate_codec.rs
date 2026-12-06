fn rev_bits(val: i64, nbits: usize) -> i64 {
    let mut v = val;
    let mut r = 0i64;
    for _ in 0..nbits {
        r = (r << 1) | (v & 1);
        v >>= 1;
    }
    r
}

fn put_bits(out: &mut [i64], out_len: &mut usize, bit_buf: &mut i64, bit_cnt: &mut i64, code: i64, nbits: i64) {
    let mut bb = *bit_buf | (code << *bit_cnt);
    let mut bc = *bit_cnt + nbits;
    while bc >= 8 {
        out[*out_len] = bb & 255;
        *out_len += 1;
        bb >>= 8;
        bc -= 8;
    }
    *bit_buf = bb;
    *bit_cnt = bc;
}

fn get_bits(inp: &[i64], inp_len: usize, byte_pos: &mut usize, bit_buf: &mut i64, bit_cnt: &mut i64, nbits: i64) -> i64 {
    while *bit_cnt < nbits {
        let b = if *byte_pos < inp_len {
            let v = inp[*byte_pos];
            *byte_pos += 1;
            v
        } else {
            0
        };
        *bit_buf |= b << *bit_cnt;
        *bit_cnt += 8;
    }
    let res = *bit_buf & ((1i64 << nbits) - 1);
    *bit_buf >>= nbits;
    *bit_cnt -= nbits;
    res
}

fn main() {
    const MOD_V: i64 = 1000000007;
    const BLK_SIZE: usize = 16384;
    const N_BLOCKS: usize = 16;
    const HT_SIZE: usize = 4096;
    const MAX_CHAIN: usize = 16;

    let mut sym_code = [0i64; 288];
    let mut sym_len = [0i64; 288];
    for s in 0..=287i64 {
        let idx = s as usize;
        if s <= 143 { sym_code[idx] = rev_bits(48 + s, 8); sym_len[idx] = 8; }
        else if s <= 255 { sym_code[idx] = rev_bits(400 + (s - 144), 9); sym_len[idx] = 9; }
        else if s <= 279 { sym_code[idx] = rev_bits(s - 256, 7); sym_len[idx] = 7; }
        else { sym_code[idx] = rev_bits(192 + (s - 280), 8); sym_len[idx] = 8; }
    }

    let len_base: [i64; 29] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
    let len_extra: [i64; 29] = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
    let dist_base: [i64; 30] = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];
    let dist_extra: [i64; 30] = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];

    let mut dec_lut = [-1i64; 512];
    for s in 0..=287usize {
        let nb = sym_len[s];
        let rc = sym_code[s] as usize;
        let step = 1usize << nb;
        let mut v = rc;
        while v < 512 {
            dec_lut[v] = ((s as i64) << 4) | nb;
            v += step;
        }
    }

    let mut src = vec![0i64; BLK_SIZE];
    let mut dec = vec![0i64; BLK_SIZE];
    let mut enc = vec![0i64; BLK_SIZE * 2];
    let mut head = vec![-1isize; HT_SIZE];
    let mut prev = vec![-1isize; BLK_SIZE];
    let mut rng: i64 = 11223344;
    let mut total_bits: i64 = 0;
    let mut ck: i64 = 0;

    for pass in 0..4usize {
        for bi in 0..N_BLOCKS {
            for i in 0..BLK_SIZE {
                if (i & 63) < 40 {
                    let mut v = 97 + ((i + bi * 3 + pass) % 24) as i64;
                    if (i & 7) == 0 { v = 32; }
                    if (i & 15) == 15 { v = 58; }
                    src[i] = v;
                } else {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    src[i] = (rng >> 8) & 127;
                }
            }
            head.fill(-1);
            let mut enc_len = 0usize;
            let mut bit_buf = 0i64;
            let mut bit_cnt = 0i64;
            let mut pos = 0usize;
            while pos < BLK_SIZE {
                let mut best_len = 0usize;
                let mut best_dist = 0usize;
                if pos + 3 <= BLK_SIZE {
                    let h = (((src[pos] * 31 + src[pos + 1]) * 31 + src[pos + 2]) & 4095) as usize;
                    let mut cand = head[h];
                    prev[pos] = cand;
                    head[h] = pos as isize;
                    let mut steps = 0usize;
                    while cand >= 0 && steps < MAX_CHAIN {
                        let cu = cand as usize;
                        let dist = pos - cu;
                        if dist > 0 && dist <= 32768 {
                            let max_l = (BLK_SIZE - pos).min(258);
                            let mut ml = 0usize;
                            while ml < max_l && src[cu + ml] == src[pos + ml] { ml += 1; }
                            if ml >= 3 && ml > best_len {
                                best_len = ml;
                                best_dist = dist;
                                if best_len == 258 { break; }
                            }
                        }
                        cand = prev[cu];
                        steps += 1;
                    }
                }
                if best_len >= 3 {
                    let mut li = 0usize;
                    while li < 28 && len_base[li + 1] <= best_len as i64 { li += 1; }
                    let lsym = 257 + li;
                    put_bits(&mut enc, &mut enc_len, &mut bit_buf, &mut bit_cnt, sym_code[lsym], sym_len[lsym]);
                    if len_extra[li] > 0 {
                        put_bits(&mut enc, &mut enc_len, &mut bit_buf, &mut bit_cnt, best_len as i64 - len_base[li], len_extra[li]);
                    }
                    let mut di = 0usize;
                    while di < 29 && dist_base[di + 1] <= best_dist as i64 { di += 1; }
                    put_bits(&mut enc, &mut enc_len, &mut bit_buf, &mut bit_cnt, rev_bits(di as i64, 5), 5);
                    if dist_extra[di] > 0 {
                        put_bits(&mut enc, &mut enc_len, &mut bit_buf, &mut bit_cnt, best_dist as i64 - dist_base[di], dist_extra[di]);
                    }
                    let end_pos = pos + best_len;
                    for p2 in (pos + 1)..end_pos.min(BLK_SIZE - 2) {
                        let h2 = (((src[p2] * 31 + src[p2 + 1]) * 31 + src[p2 + 2]) & 4095) as usize;
                        prev[p2] = head[h2];
                        head[h2] = p2 as isize;
                    }
                    pos = end_pos;
                } else {
                    let lit = src[pos] as usize;
                    put_bits(&mut enc, &mut enc_len, &mut bit_buf, &mut bit_cnt, sym_code[lit], sym_len[lit]);
                    pos += 1;
                }
            }
            put_bits(&mut enc, &mut enc_len, &mut bit_buf, &mut bit_cnt, sym_code[256], sym_len[256]);
            total_bits += (enc_len as i64) * 8 + bit_cnt;
            if bit_cnt > 0 {
                enc[enc_len] = bit_buf & 255;
                enc_len += 1;
            }

            let mut byte_pos = 0usize;
            bit_buf = 0; bit_cnt = 0;
            let mut dpos = 0usize;
            let elen = enc_len;
            loop {
                while bit_cnt < 9 && byte_pos < elen {
                    bit_buf |= enc[byte_pos] << bit_cnt;
                    byte_pos += 1;
                    bit_cnt += 8;
                }
                let entry = dec_lut[(bit_buf & 511) as usize];
                let sym = entry >> 4;
                let nb = entry & 15;
                bit_buf >>= nb; bit_cnt -= nb;
                if sym < 256 {
                    dec[dpos] = sym; dpos += 1;
                } else if sym == 256 {
                    break;
                } else {
                    let li = (sym - 257) as usize;
                    let mut mlen = len_base[li];
                    if len_extra[li] > 0 {
                        mlen += get_bits(&enc, elen, &mut byte_pos, &mut bit_buf, &mut bit_cnt, len_extra[li]);
                    }
                    let di = rev_bits(get_bits(&enc, elen, &mut byte_pos, &mut bit_buf, &mut bit_cnt, 5), 5) as usize;
                    let mut mdist = dist_base[di];
                    if dist_extra[di] > 0 {
                        mdist += get_bits(&enc, elen, &mut byte_pos, &mut bit_buf, &mut bit_cnt, dist_extra[di]);
                    }
                    let mdu = mdist as usize;
                    for _ in 0..mlen {
                        dec[dpos] = dec[dpos - mdu];
                        dpos += 1;
                    }
                }
            }
            assert_eq!(dpos, BLK_SIZE);
            let mut h_blk = elen as i64;
            for i in 0..BLK_SIZE {
                assert_eq!(dec[i], src[i]);
                if (i & 7) == 0 { h_blk = (h_blk * 131 + dec[i]) % MOD_V; }
            }
            ck = (ck * 31 + h_blk) % MOD_V;
        }
    }
    println!("{}\n{}", total_bits, ck);
}
