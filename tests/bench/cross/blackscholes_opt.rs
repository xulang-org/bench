fn exp_poly(x_in: f64) -> f64 {
    let neg = x_in < 0.0;
    let mut x = if neg { -x_in } else { x_in };
    let ln2 = 0.6931471805599453f64;
    let mut k = 0;
    while x > 0.35 {
        x -= ln2;
        k += 1;
    }
    let mut p = 1.0
        + x * (1.0
            + x * (0.5
                + x * ((1.0 / 6.0)
                    + x * ((1.0 / 24.0)
                        + x * ((1.0 / 120.0)
                            + x * ((1.0 / 720.0)
                                + x * ((1.0 / 5040.0) + x * (1.0 / 40320.0))))))));
    for _ in 0..k {
        p *= 2.0;
    }
    if neg { 1.0 / p } else { p }
}

fn ln_poly(x_in: f64) -> f64 {
    let ln2 = 0.6931471805599453f64;
    let mut x = x_in;
    let mut k = 0i32;
    while x > 1.4142135623730951 {
        x *= 0.5;
        k += 1;
    }
    while x < 0.7071067811865475 {
        x *= 2.0;
        k -= 1;
    }
    let u = (x - 1.0) / (x + 1.0);
    let u2 = u * u;
    let s = 1.0
        + u2 * ((1.0 / 3.0)
            + u2 * ((1.0 / 5.0)
                + u2 * ((1.0 / 7.0)
                    + u2 * ((1.0 / 9.0) + u2 * ((1.0 / 11.0) + u2 * (1.0 / 13.0))))));
    2.0 * u * s + (k as f64) * ln2
}

fn cndf(x_in: f64) -> f64 {
    let inv_sqrt2pi = 0.3989422804014327f64;
    let ax = x_in.abs();
    let k = 1.0 / (1.0 + 0.2316419 * ax);
    let poly = k * (0.319381530 + k * (-0.356563782 + k * (1.781477937 + k * (-1.821255978 + k * 1.330274429))));
    let pdf = inv_sqrt2pi * exp_poly(-0.5 * ax * ax);
    let w = 1.0 - pdf * poly;
    if x_in < 0.0 { 1.0 - w } else { w }
}

fn main() {
    let n_opts = 250000;
    let (mut call_sum, mut put_sum) = (0.0f64, 0.0f64);
    let mut rng: i64 = 987654321;

    for _ in 0..n_opts {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let s = 40.0 + ((rng % 8000) as f64) * 0.01;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let k_strike = 40.0 + ((rng % 8000) as f64) * 0.01;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let t_mat = 0.25 + ((rng % 400) as f64) * 0.005;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let vol = 0.12 + ((rng % 400) as f64) * 0.001;
        let rate = 0.05f64;

        let vol_sqrt_t = vol * t_mat.sqrt();
        let d1 = (ln_poly(s / k_strike) + (rate + 0.5 * vol * vol) * t_mat) / vol_sqrt_t;
        let d2 = d1 - vol_sqrt_t;
        let disc = exp_poly(-rate * t_mat);

        let (n_d1, n_d2) = (cndf(d1), cndf(d2));
        call_sum += s * n_d1 - k_strike * disc * n_d2;
        put_sum += k_strike * disc * (1.0 - n_d2) - s * (1.0 - n_d1);
    }
    println!(
        "{}\n{}",
        (call_sum * 0.01 + 0.5).floor() as i64,
        (put_sum * 0.01 + 0.5).floor() as i64
    );
}
