fn main() {
    let n: usize = 160;
    let rounds: i64 = 30;
    let mut a = vec![0.0f64; n * n];
    let mut b = vec![0.0f64; n];
    let mut y = vec![0.0f64; n];
    let mut x = vec![0.0f64; n];

    let mut diag_sum = 0.0f64;
    let mut sol_sum = 0.0f64;
    let mut r: i64 = 0;
    while r < rounds {
        let mut i: usize = 0;
        while i < n {
            let ii = i as i64;
            b[i] = 1.0 + ((ii + r) % 11) as f64 * 0.1;
            let mut j: usize = 0;
            while j < i {
                let jj = j as i64;
                let v = (((ii * 31 + jj * 17 + r * 13) % 29) - 14) as f64 * 0.002;
                a[i * n + j] = v;
                a[j * n + i] = v;
                j += 1;
            }
            a[i * n + i] = 10.0 + ((ii * 7 + r * 3) % 19) as f64 * 0.1;
            i += 1;
        }

        i = 0;
        while i < n {
            let row_i = i * n;
            let mut j: usize = 0;
            while j < i {
                let row_j = j * n;
                let mut s = a[row_i + j];
                let mut k: usize = 0;
                while k < j {
                    s -= a[row_i + k] * a[row_j + k];
                    k += 1;
                }
                a[row_i + j] = s / a[row_j + j];
                j += 1;
            }
            let mut s = a[row_i + i];
            let mut k: usize = 0;
            while k < i {
                let v = a[row_i + k];
                s -= v * v;
                k += 1;
            }
            a[row_i + i] = s.sqrt();
            i += 1;
        }

        i = 0;
        while i < n {
            let row_i = i * n;
            let mut s = b[i];
            let mut k: usize = 0;
            while k < i {
                s -= a[row_i + k] * y[k];
                k += 1;
            }
            y[i] = s / a[row_i + i];
            i += 1;
        }

        let mut ib: i64 = (n as i64) - 1;
        while ib >= 0 {
            let iu = ib as usize;
            let mut s = y[iu];
            let mut k: usize = iu + 1;
            while k < n {
                s -= a[k * n + iu] * x[k];
                k += 1;
            }
            x[iu] = s / a[iu * n + iu];
            ib -= 1;
        }

        i = 0;
        while i < n {
            diag_sum += a[i * n + i];
            sol_sum += x[i].abs();
            i += 1;
        }
        r += 1;
    }

    println!(
        "{}\n{}",
        (diag_sum * 100.0 + 0.5).floor() as i64,
        (sol_sum * 1000.0 + 0.5).floor() as i64
    );
}
