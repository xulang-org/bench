fn bitrev7(x: usize) -> usize {
    let mut r = 0usize;
    for i in 0..7 {
        r = (r << 1) | ((x >> i) & 1);
    }
    r
}

#[inline]
fn mod_q(a: i64) -> i64 {
    let mut r = a % 3329;
    if r < 0 { r += 3329; }
    r
}

fn ntt_fwd(a: &mut [i64], off: usize, zetas: &[i64]) {
    let mut k = 1usize;
    let mut len = 128usize;
    while len >= 2 {
        let mut start = 0usize;
        while start < 256 {
            let z = zetas[k];
            k += 1;
            for j in start..(start + len) {
                let t = (z * a[off + j + len]) % 3329;
                let u = a[off + j];
                let mut hi = u + t;
                if hi >= 3329 { hi -= 3329; }
                let mut lo = u - t;
                if lo < 0 { lo += 3329; }
                a[off + j] = hi;
                a[off + j + len] = lo;
            }
            start += len * 2;
        }
        len >>= 1;
    }
}

fn ntt_inv(a: &mut [i64], off: usize, zetas: &[i64]) {
    let mut k = 127usize;
    let mut len = 2usize;
    while len <= 128 {
        let mut start = 0usize;
        while start < 256 {
            let z = zetas[k];
            k = k.wrapping_sub(1);
            for j in start..(start + len) {
                let t = a[off + j];
                let mut sum = t + a[off + j + len];
                if sum >= 3329 { sum -= 3329; }
                let mut diff = a[off + j + len] - t;
                if diff < 0 { diff += 3329; }
                a[off + j] = sum;
                a[off + j + len] = (z * diff) % 3329;
            }
            start += len * 2;
        }
        len <<= 1;
    }
    for j in 0..256 {
        a[off + j] = (a[off + j] * 3303) % 3329;
    }
}

fn basemul_acc(r: &mut [i64], roff: usize, a: &[i64], aoff: usize, b: &[i64], boff: usize, zetas: &[i64]) {
    for i in 0..64 {
        let z = zetas[64 + i];
        let i0 = i * 4;
        let (a0, a1, b0, b1) = (a[aoff + i0], a[aoff + i0 + 1], b[boff + i0], b[boff + i0 + 1]);
        let c0 = (a0 * b0 + ((a1 * b1) % 3329) * z) % 3329;
        let c1 = (a0 * b1 + a1 * b0) % 3329;
        r[roff + i0] = (r[roff + i0] + c0) % 3329;
        r[roff + i0 + 1] = (r[roff + i0 + 1] + c1) % 3329;

        let i1 = i0 + 2;
        let (a2, a3, b2, b3) = (a[aoff + i1], a[aoff + i1 + 1], b[boff + i1], b[boff + i1 + 1]);
        let d0 = (a2 * b2 + ((a3 * b3) % 3329) * (3329 - z)) % 3329;
        let d1 = (a2 * b3 + a3 * b2) % 3329;
        r[roff + i1] = (r[roff + i1] + d0) % 3329;
        r[roff + i1 + 1] = (r[roff + i1 + 1] + d1) % 3329;
    }
}

fn main() {
    let mod_v: i64 = 1_000_000_007;
    let q = 3329i64;
    let k_dim = 3usize;
    let rounds = 800usize;

    let mut pow_z = [0i64; 128];
    let mut cur = 1i64;
    for item in pow_z.iter_mut() {
        *item = cur;
        cur = (cur * 17) % q;
    }
    let mut zetas = [0i64; 128];
    for i in 0..128 {
        zetas[i] = pow_z[bitrev7(i)];
    }

    let mut mat_a = vec![0i64; k_dim * k_dim * 256];
    let mut vec_s = vec![0i64; k_dim * 256];
    let mut vec_e = vec![0i64; k_dim * 256];
    let mut vec_t = vec![0i64; k_dim * 256];

    let mut rng: i64 = 654321987;
    for item in mat_a.iter_mut() {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        *item = (rng >> 8) % q;
    }

    let (mut coeff_sum, mut ck) = (0i64, 0i64);
    for rd in 0..rounds {
        for i in 0..(k_dim * 256) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            vec_s[i] = mod_q(((rng >> 8) & 3) - ((rng >> 10) & 3));
            rng = (rng * 1103515245 + 12345) & 2147483647;
            vec_e[i] = mod_q(((rng >> 8) & 3) - ((rng >> 10) & 3));
            vec_t[i] = 0;
        }
        for r in 0..k_dim {
            ntt_fwd(&mut vec_s, r * 256, &zetas);
        }
        for r in 0..k_dim {
            for c in 0..k_dim {
                basemul_acc(&mut vec_t, r * 256, &mat_a, (r * k_dim + c) * 256, &vec_s, c * 256, &zetas);
            }
            ntt_inv(&mut vec_t, r * 256, &zetas);
            for i in 0..256 {
                vec_t[r * 256 + i] = (vec_t[r * 256 + i] + vec_e[r * 256 + i]) % q;
            }
        }
        let mut h = 0i64;
        for (i, &v) in vec_t.iter().enumerate() {
            coeff_sum += v;
            if (i & 15) == 0 {
                h = (h * 131 + v) % mod_v;
            }
        }
        mat_a[(rd * 17) % (k_dim * k_dim * 256)] = (vec_t[0] + vec_t[255]) % q;
        ck = (ck * 31 + h) % mod_v;
    }
    println!("{coeff_sum}\n{ck}");
}
