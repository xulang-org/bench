fn main() {
    const MOD_V: i64 = 1000000007;
    const W: usize = 256;
    const H: usize = 256;
    const BLOCKS_X: usize = 32;
    const BLOCKS_Y: usize = 32;

    let qmat: [i64; 64] = [
        16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55,
        14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
        18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
        49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99,
    ];
    let zigzag: [usize; 64] = [
        0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
        12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
        58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
    ];
    let dct_c: [i64; 64] = [
        362, 362, 362, 362, 362, 362, 362, 362,
        502, 426, 284, 100, -100, -284, -426, -502,
        473, 196, -196, -473, -473, -196, 196, 473,
        426, -100, -502, -284, 284, 502, 100, -426,
        362, -362, -362, 362, 362, -362, -362, 362,
        284, -502, 100, 426, -426, -100, 502, -284,
        196, -473, 473, -196, -196, 473, -473, 196,
        100, -284, 426, -502, 502, -426, 284, -100,
    ];

    let mut img = vec![0i64; W * H];
    let mut rng: i64 = 66778899;
    for y in 0..H {
        for x in 0..W {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            img[y * W + x] = ((((x * 3 + y * 5) >> 2) as i64) + (rng & 31)) & 255;
        }
    }

    let mut tmp = [0i64; 64];
    let mut coef = [0i64; 64];
    let mut zz = [0i64; 64];
    let mut recon = [0i64; 64];
    let mut total_rle_tokens: i64 = 0;
    let mut ck: i64 = 0;

    for pass in 0..16i64 {
        let mut prev_dc: i64 = 0;
        for by in 0..BLOCKS_Y {
            for bx in 0..BLOCKS_X {
                let base_y = by * 8;
                let base_x = bx * 8;
                for u in 0..8 {
                    let cu_off = u * 8;
                    for col in 0..8 {
                        let mut sum: i64 = 0;
                        for r in 0..8 {
                            sum += dct_c[cu_off + r] * (img[(base_y + r) * W + base_x + col] - 128 + pass);
                        }
                        tmp[u * 8 + col] = sum / 1024;
                    }
                }
                for u in 0..8 {
                    for v in 0..8 {
                        let cv_off = v * 8;
                        let mut sum: i64 = 0;
                        for col in 0..8 { sum += tmp[u * 8 + col] * dct_c[cv_off + col]; }
                        let val = sum / 1024;
                        let q = qmat[u * 8 + v];
                        coef[u * 8 + v] = if val >= 0 { (val + q / 2) / q } else { -((-val + q / 2) / q) };
                    }
                }
                for i in 0..64 { zz[i] = coef[zigzag[i]]; }
                let dc_diff = zz[0] - prev_dc;
                prev_dc = zz[0];
                let mut bh = dc_diff & 65535;
                total_rle_tokens += 1;
                let mut last_nz = 63usize;
                while last_nz > 0 && zz[last_nz] == 0 { last_nz -= 1; }
                let mut zeros: i64 = 0;
                for i in 1..=last_nz {
                    if zz[i] == 0 {
                        zeros += 1;
                        if zeros == 16 {
                            total_rle_tokens += 1;
                            bh = (bh * 33 + 240) % MOD_V;
                            zeros = 0;
                        }
                    } else {
                        total_rle_tokens += 1;
                        bh = (bh * 33 + (zeros << 8) + (zz[i] & 255)) % MOD_V;
                        zeros = 0;
                    }
                }
                if last_nz < 63 { total_rle_tokens += 1; }
                for i in 0..64 { coef[i] *= qmat[i]; }
                for r in 0..8 {
                    for v in 0..8 {
                        let mut sum: i64 = 0;
                        for u in 0..8 { sum += dct_c[u * 8 + r] * coef[u * 8 + v]; }
                        tmp[r * 8 + v] = sum / 1024;
                    }
                }
                for r in 0..8 {
                    for c in 0..8 {
                        let mut sum: i64 = 0;
                        for v in 0..8 { sum += tmp[r * 8 + v] * dct_c[v * 8 + c]; }
                        let mut px = (sum / 1024) + 128;
                        if px < 0 { px = 0; } else if px > 255 { px = 255; }
                        recon[r * 8 + c] = px;
                    }
                }
                ck = (ck * 31 + bh + recon[0] + recon[63]) % MOD_V;
            }
        }
    }
    println!("{}\n{}", total_rle_tokens, ck);
}
