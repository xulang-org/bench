const B3_IV: [u32; 8] = [
    0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
    0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
];

const MSG_PERM: [usize; 16] = [
    2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8,
];

#[inline(always)]
fn b3_g(st: &mut [u32; 16], a: usize, b: usize, c: usize, d: usize, mx: u32, my: u32) {
    st[a] = st[a].wrapping_add(st[b]).wrapping_add(mx);
    st[d] = (st[d] ^ st[a]).rotate_right(16);
    st[c] = st[c].wrapping_add(st[d]);
    st[b] = (st[b] ^ st[c]).rotate_right(12);
    st[a] = st[a].wrapping_add(st[b]).wrapping_add(my);
    st[d] = (st[d] ^ st[a]).rotate_right(8);
    st[c] = st[c].wrapping_add(st[d]);
    st[b] = (st[b] ^ st[c]).rotate_right(7);
}

fn b3_compress(cv: &[u32; 8], m: &mut [u32; 16], counter: u64, block_len: u32, flags: u32) -> [u32; 8] {
    let mut st = [0u32; 16];
    let mut mtmp = [0u32; 16];
    let mut i = 0usize;
    while i < 8 {
        st[i] = cv[i];
        i += 1;
    }
    st[8] = B3_IV[0];
    st[9] = B3_IV[1];
    st[10] = B3_IV[2];
    st[11] = B3_IV[3];
    st[12] = counter as u32;
    st[13] = (counter >> 32) as u32;
    st[14] = block_len;
    st[15] = flags;

    let mut r = 0usize;
    while r < 7 {
        b3_g(&mut st, 0, 4, 8, 12, m[0], m[1]);
        b3_g(&mut st, 1, 5, 9, 13, m[2], m[3]);
        b3_g(&mut st, 2, 6, 10, 14, m[4], m[5]);
        b3_g(&mut st, 3, 7, 11, 15, m[6], m[7]);
        b3_g(&mut st, 0, 5, 10, 15, m[8], m[9]);
        b3_g(&mut st, 1, 6, 11, 12, m[10], m[11]);
        b3_g(&mut st, 2, 7, 8, 13, m[12], m[13]);
        b3_g(&mut st, 3, 4, 9, 14, m[14], m[15]);
        if r < 6 {
            let mut k = 0usize;
            while k < 16 {
                mtmp[k] = m[MSG_PERM[k]];
                k += 1;
            }
            *m = mtmp;
        }
        r += 1;
    }
    let mut out = [0u32; 8];
    i = 0;
    while i < 8 {
        out[i] = st[i] ^ st[i + 8];
        i += 1;
    }
    out
}

fn main() {
    let buf_len: usize = 32768;
    let n_chunks: usize = buf_len / 1024;
    let rounds: usize = 60;
    let mut buf = vec![0u8; buf_len];
    let mut i = 0usize;
    while i < buf_len {
        buf[i] = ((i * 31 + 17) & 255) as u8;
        i += 1;
    }

    let mut last_cv = B3_IV;
    let mut m = [0u32; 16];
    let mut cv_stack = [[0u32; 8]; 64];
    let mut total_chunks: i64 = 0;

    let mut r = 0usize;
    while r < rounds {
        let mut k = 0usize;
        while k < 8 {
            let w = last_cv[k];
            let pos = (r * 997 + k * 4099) % (buf_len - 4);
            buf[pos] ^= (w & 255) as u8;
            buf[pos + 1] ^= ((w >> 8) & 255) as u8;
            buf[pos + 2] ^= ((w >> 16) & 255) as u8;
            buf[pos + 3] ^= ((w >> 24) & 255) as u8;
            k += 1;
        }
        let mut sp = 0usize;
        let mut cidx = 0usize;
        while cidx < n_chunks {
            let mut cv = B3_IV;
            let base = cidx * 1024;
            let mut blk = 0usize;
            while blk < 16 {
                let off = base + blk * 64;
                let mut wi = 0usize;
                while wi < 16 {
                    let bo = off + wi * 4;
                    m[wi] = (buf[bo] as u32)
                        | ((buf[bo + 1] as u32) << 8)
                        | ((buf[bo + 2] as u32) << 16)
                        | ((buf[bo + 3] as u32) << 24);
                    wi += 1;
                }
                let mut fl = 0u32;
                if blk == 0 { fl |= 1; }
                if blk == 15 { fl |= 2; }
                cv = b3_compress(&cv, &mut m, cidx as u64, 64, fl);
                blk += 1;
            }
            let mut total = cidx + 1;
            while (total & 1) == 0 && sp > 0 {
                sp -= 1;
                k = 0;
                while k < 8 {
                    m[k] = cv_stack[sp][k];
                    m[k + 8] = cv[k];
                    k += 1;
                }
                let mut fl = 4u32;
                if cidx == n_chunks - 1 && sp == 0 { fl |= 8; }
                cv = b3_compress(&B3_IV, &mut m, 0, 64, fl);
                total >>= 1;
            }
            cv_stack[sp] = cv;
            sp += 1;
            cidx += 1;
        }
        while sp > 1 {
            sp -= 1;
            let right = cv_stack[sp];
            sp -= 1;
            let left = cv_stack[sp];
            k = 0;
            while k < 8 {
                m[k] = left[k];
                m[k + 8] = right[k];
                k += 1;
            }
            let fl = 4u32 | if sp == 0 { 8 } else { 0 };
            cv_stack[sp] = b3_compress(&B3_IV, &mut m, 0, 64, fl);
            sp += 1;
        }
        last_cv = cv_stack[0];
        total_chunks += n_chunks as i64;
        r += 1;
    }

    println!("{}", total_chunks);
    let mut hex = String::with_capacity(64);
    let digits = b"0123456789abcdef";
    let mut w = 0usize;
    while w < 8 {
        let v = last_cv[w];
        let bs = [v as u8, (v >> 8) as u8, (v >> 16) as u8, (v >> 24) as u8];
        let mut bi = 0usize;
        while bi < 4 {
            hex.push(digits[(bs[bi] >> 4) as usize] as char);
            hex.push(digits[(bs[bi] & 15) as usize] as char);
            bi += 1;
        }
        w += 1;
    }
    println!("{}", hex);
}
