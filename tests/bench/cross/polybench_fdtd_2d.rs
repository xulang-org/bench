fn main() {
    let nx: usize = 128;
    let ny: usize = 128;
    let nn = nx * ny;
    let tmax: i64 = 180;
    let inv_nn = 1.0f64 / (nn as f64);

    let mut ex = vec![0.0f64; nn];
    let mut ey = vec![0.0f64; nn];
    let mut hz = vec![0.0f64; nn];

    let mut i: usize = 0;
    while i < nx {
        let mut j: usize = 0;
        while j < ny {
            let idx = i * ny + j;
            ex[idx] = ((i * (j + 1)) as f64) * inv_nn;
            ey[idx] = ((i * (j + 2)) as f64) * inv_nn;
            hz[idx] = ((i * (j + 3)) as f64) * inv_nn;
            j += 1;
        }
        i += 1;
    }

    let mut t: i64 = 0;
    while t < tmax {
        let ft = (t as f64) * 0.01;
        let mut j: usize = 0;
        while j < ny {
            ey[j] = ft;
            j += 1;
        }
        i = 1;
        while i < nx {
            let base = i * ny;
            let prev = base - ny;
            j = 0;
            while j < ny {
                ey[base + j] -= 0.5 * (hz[base + j] - hz[prev + j]);
                j += 1;
            }
            i += 1;
        }
        i = 0;
        while i < nx {
            let base = i * ny;
            j = 1;
            while j < ny {
                ex[base + j] -= 0.5 * (hz[base + j] - hz[base + j - 1]);
                j += 1;
            }
            i += 1;
        }
        i = 0;
        while i < nx - 1 {
            let base = i * ny;
            let nxt = base + ny;
            j = 0;
            while j < ny - 1 {
                hz[base + j] -= 0.7 * (ex[base + j + 1] - ex[base + j] + ey[nxt + j] - ey[base + j]);
                j += 1;
            }
            i += 1;
        }
        t += 1;
    }

    let mut e_energy = 0.0f64;
    let mut hz_abs = 0.0f64;
    let mut k: usize = 0;
    while k < nn {
        e_energy += ex[k] * ex[k] + ey[k] * ey[k];
        hz_abs += hz[k].abs();
        k += 1;
    }
    println!(
        "{}\n{}",
        (e_energy * 100.0 + 0.5).floor() as i64,
        (hz_abs * 100.0 + 0.5).floor() as i64
    );
}
