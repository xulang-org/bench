fn main() {
    let (n_frames, frame_len, n_biquads) = (384usize, 1024usize, 4usize);
    let b0 = [0.0674552738890719, 0.2928932188134525, 0.1453240415591731, 0.4208077785354328];
    let b1 = [0.1349105477781438, 0.0, -0.2906480831183462, 0.8416155570708656];
    let b2 = [0.0674552738890719, -0.2928932188134525, 0.1453240415591731, 0.4208077785354328];
    let a1 = [-1.1429805025399011, -0.585786437626905, -0.7834512345678901, 0.3695273773512415];
    let a2 = [0.4128015980961886, 0.1715728752538099, 0.3210987654321099, 0.1958157126558319];
    let fir = [0.012, 0.025, 0.044, 0.068, 0.092, 0.114, 0.130, 0.140, 0.140, 0.130, 0.114, 0.092, 0.068, 0.044, 0.025, 0.012];

    let mut z1 = [0.0f64; 8];
    let mut z2 = [0.0f64; 8];
    let mut hist_l = [0.0f64; 16];
    let mut hist_r = [0.0f64; 16];
    let mut hpos = 0usize;
    let mut buf_l = vec![0.0f64; frame_len];
    let mut buf_r = vec![0.0f64; frame_len];
    let mut rng: i64 = 987654321;
    let mut peak_crossings: i64 = 0;
    let mut rms_sum = 0.0;

    for fr in 0..n_frames {
        for s in 0..frame_len {
            let t1 = (((s * 7 + fr * 13) & 63) as i64) - 32;
            let t2 = (((s * 19 + fr * 5) & 127) as i64) - 64;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let noise = ((rng & 255) - 128) as f64 / 2048.0;
            buf_l[s] = (t1 as f64) / 32.0 + (t2 as f64) / 128.0 + noise;
            buf_r[s] = (t2 as f64) / 64.0 - (t1 as f64) / 48.0 - noise;
        }
        let mut sq_sum = 0.0;
        let mut prev_l = 0.0;
        for s in 0..frame_len {
            let mut xl = buf_l[s];
            let mut xr = buf_r[s];
            for st in 0..n_biquads {
                let yl = b0[st] * xl + z1[st];
                z1[st] = b1[st] * xl - a1[st] * yl + z2[st];
                z2[st] = b2[st] * xl - a2[st] * yl;
                xl = yl;
                let r_idx = 4 + st;
                let yr = b0[st] * xr + z1[r_idx];
                z1[r_idx] = b1[st] * xr - a1[st] * yr + z2[r_idx];
                z2[r_idx] = b2[st] * xr - a2[st] * yr;
                xr = yr;
            }
            hist_l[hpos] = xl;
            hist_r[hpos] = xr;
            if (s & 1) == 1 {
                let mut fl = 0.0;
                let mut fr_s = 0.0;
                for k in 0..16 {
                    let idx = (hpos.wrapping_sub(k)) & 15;
                    let c = fir[k];
                    fl += c * hist_l[idx];
                    fr_s += c * hist_r[idx];
                }
                if (prev_l <= 0.0005 && fl > 0.0005) || (prev_l >= -0.0005 && fl < -0.0005) {
                    peak_crossings += 1;
                }
                prev_l = fl;
                sq_sum += fl * fl + fr_s * fr_s;
            }
            hpos = (hpos + 1) & 15;
        }
        rms_sum += (sq_sum / (frame_len as f64)).sqrt();
    }
    println!("{}\n{}", peak_crossings, (rms_sum * 10000.0 + 0.5).floor() as i64);
}
