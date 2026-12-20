fn main() {
    const MOD_V: i64 = 1000000007;
    const W: usize = 256;
    const H: usize = 256;
    const NPIX: usize = W * H;
    const NBYTES: usize = NPIX * 4;

    let mut src = vec![0i64; NBYTES];
    let mut dec = vec![0i64; NBYTES];
    let mut enc = vec![0i64; 14 + NPIX * 5 + 8];

    let mut rng: i64 = 77889901;
    for y in 0..H {
        for x in 0..W {
            let idx = (y * W + x) * 4;
            if y >= 40 && y < 100 && x >= 32 && x < 160 {
                let band = ((x >> 4) & 3) as i64;
                src[idx] = 40 + band * 20;
                src[idx + 1] = 120 + band * 15;
                src[idx + 2] = 200 - band * 10;
                src[idx + 3] = 255;
            } else if y >= 110 && y < 200 {
                src[idx] = ((x + y) & 255) as i64;
                src[idx + 1] = ((x * 2 + y) & 255) as i64;
                src[idx + 2] = ((y * 2 + (x >> 1)) & 255) as i64;
                src[idx + 3] = 255;
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                src[idx] = ((x as i64) ^ (rng >> 8)) & 255;
                src[idx + 1] = ((y as i64) ^ (rng >> 12)) & 255;
                src[idx + 2] = (((x + y) as i64) ^ (rng >> 16)) & 255;
                src[idx + 3] = if (rng & 7) == 0 { 128 + ((rng >> 4) & 127) } else { 255 };
            }
        }
    }

    let mut idx_r = [0i64; 64];
    let mut idx_g = [0i64; 64];
    let mut idx_b = [0i64; 64];
    let mut idx_a = [0i64; 64];

    let mut total_encoded: i64 = 0;
    let mut ck: i64 = 0;
    for pass in 0..16i64 {
        for i in 0..NBYTES {
            src[i] = (src[i] + ((i as i64 + pass) & 1)) & 255;
        }
        enc[0] = 113; enc[1] = 111; enc[2] = 105; enc[3] = 102;
        enc[4] = 0; enc[5] = 0; enc[6] = 1; enc[7] = 0;
        enc[8] = 0; enc[9] = 0; enc[10] = 1; enc[11] = 0;
        enc[12] = 4; enc[13] = 0;
        let mut ep = 14usize;

        idx_r.fill(0); idx_g.fill(0); idx_b.fill(0); idx_a.fill(0);
        let (mut pr, mut pg, mut pb, mut pa) = (0i64, 0i64, 0i64, 255i64);
        let mut run = 0i64;

        for p in 0..NPIX {
            let off = p * 4;
            let (r, g, b, a) = (src[off], src[off + 1], src[off + 2], src[off + 3]);
            if r == pr && g == pg && b == pb && a == pa {
                run += 1;
                if run == 62 || p == NPIX - 1 {
                    enc[ep] = 192 | (run - 1);
                    ep += 1;
                    run = 0;
                }
            } else {
                if run > 0 {
                    enc[ep] = 192 | (run - 1);
                    ep += 1;
                    run = 0;
                }
                let hp = ((r * 3 + g * 5 + b * 7 + a * 11) & 63) as usize;
                if idx_r[hp] == r && idx_g[hp] == g && idx_b[hp] == b && idx_a[hp] == a {
                    enc[ep] = hp as i64;
                    ep += 1;
                } else {
                    idx_r[hp] = r; idx_g[hp] = g; idx_b[hp] = b; idx_a[hp] = a;
                    if a == pa {
                        let mut vr = r - pr; if vr > 127 { vr -= 256; } else if vr < -128 { vr += 256; }
                        let mut vg = g - pg; if vg > 127 { vg -= 256; } else if vg < -128 { vg += 256; }
                        let mut vb = b - pb; if vb > 127 { vb -= 256; } else if vb < -128 { vb += 256; }
                        let vg_r = vr - vg;
                        let vg_b = vb - vg;
                        if vr > -3 && vr < 2 && vg > -3 && vg < 2 && vb > -3 && vb < 2 {
                            enc[ep] = 64 | ((vr + 2) << 4) | ((vg + 2) << 2) | (vb + 2);
                            ep += 1;
                        } else if vg_r > -9 && vg_r < 8 && vg > -33 && vg < 32 && vg_b > -9 && vg_b < 8 {
                            enc[ep] = 128 | (vg + 32);
                            enc[ep + 1] = ((vg_r + 8) << 4) | (vg_b + 8);
                            ep += 2;
                        } else {
                            enc[ep] = 254; enc[ep + 1] = r; enc[ep + 2] = g; enc[ep + 3] = b;
                            ep += 4;
                        }
                    } else {
                        enc[ep] = 255; enc[ep + 1] = r; enc[ep + 2] = g; enc[ep + 3] = b; enc[ep + 4] = a;
                        ep += 5;
                    }
                }
            }
            pr = r; pg = g; pb = b; pa = a;
        }
        for i in 0..7 { enc[ep + i] = 0; }
        enc[ep + 7] = 1;
        ep += 8;
        total_encoded += ep as i64;

        idx_r.fill(0); idx_g.fill(0); idx_b.fill(0); idx_a.fill(0);
        let mut dp = 14usize;
        let end_lim = ep - 8;
        let (mut r, mut g, mut b, mut a) = (0i64, 0i64, 0i64, 255i64);
        run = 0;
        for p in 0..NPIX {
            if run > 0 {
                run -= 1;
            } else if dp < end_lim {
                let b1 = enc[dp];
                dp += 1;
                if b1 == 254 {
                    r = enc[dp]; g = enc[dp + 1]; b = enc[dp + 2]; dp += 3;
                } else if b1 == 255 {
                    r = enc[dp]; g = enc[dp + 1]; b = enc[dp + 2]; a = enc[dp + 3]; dp += 4;
                } else {
                    let tag = b1 & 192;
                    if tag == 0 {
                        let ui = b1 as usize;
                        r = idx_r[ui]; g = idx_g[ui]; b = idx_b[ui]; a = idx_a[ui];
                    } else if tag == 64 {
                        r = (r + ((b1 >> 4) & 3) - 2) & 255;
                        g = (g + ((b1 >> 2) & 3) - 2) & 255;
                        b = (b + (b1 & 3) - 2) & 255;
                    } else if tag == 128 {
                        let b2 = enc[dp];
                        dp += 1;
                        let vg = (b1 & 63) - 32;
                        r = (r + vg - 8 + ((b2 >> 4) & 15)) & 255;
                        g = (g + vg) & 255;
                        b = (b + vg - 8 + (b2 & 15)) & 255;
                    } else {
                        run = b1 & 63;
                    }
                }
                let hp = ((r * 3 + g * 5 + b * 7 + a * 11) & 63) as usize;
                idx_r[hp] = r; idx_g[hp] = g; idx_b[hp] = b; idx_a[hp] = a;
            }
            let off = p * 4;
            dec[off] = r; dec[off + 1] = g; dec[off + 2] = b; dec[off + 3] = a;
        }

        let mut h_sum = ep as i64;
        for i in 0..NBYTES {
            assert_eq!(dec[i], src[i]);
            if (i & 15) == 0 { h_sum = (h_sum * 131 + dec[i]) % MOD_V; }
        }
        ck = (ck * 31 + h_sum) % MOD_V;
    }

    println!("{}\n{}", total_encoded, ck);
}
