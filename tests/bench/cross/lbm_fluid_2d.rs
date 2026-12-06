fn main() {
    let (nx, ny, steps) = (64usize, 64usize, 140usize);
    let nc = nx * ny;
    let omega = 1.0f64 / 0.8f64;
    let u_lid = 0.08f64;

    let cx = [0isize, 1, 0, -1, 0, 1, -1, -1, 1];
    let cy = [0isize, 0, 1, 0, -1, 1, 1, -1, -1];
    let cx_f = [0.0f64, 1.0, 0.0, -1.0, 0.0, 1.0, -1.0, -1.0, 1.0];
    let cy_f = [0.0f64, 0.0, 1.0, 0.0, -1.0, 1.0, 1.0, -1.0, -1.0];
    let opp = [0usize, 3, 4, 1, 2, 7, 8, 5, 6];
    let wt = [4.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0];

    let mut solid = vec![false; nc];
    let mut f = vec![0.0f64; nc * 9];
    let mut f_next = vec![0.0f64; nc * 9];
    let mut ux_arr = vec![0.0f64; nc];
    let mut uy_arr = vec![0.0f64; nc];

    for y in 0..ny {
        for x in 0..nx {
            let idx = y * nx + x;
            let (dx, dy) = (x as isize - 24, y as isize - 28);
            if x == 0 || x == nx - 1 || y == 0 || y == ny - 1 || (dx * dx + dy * dy <= 36) {
                solid[idx] = true;
            }
            for d in 0..9 {
                f[idx * 9 + d] = wt[d];
                f_next[idx * 9 + d] = wt[d];
            }
        }
    }

    for _ in 0..steps {
        let mut idx = 0usize;
        for yi in 0..ny {
            for xi in 0..nx {
                if !solid[idx] {
                    let (mut rho, mut ux, mut uy) = (0.0f64, 0.0f64, 0.0f64);
                    let base = idx * 9;
                    for d in 0..9 {
                        let fv = f[base + d];
                        rho += fv;
                        ux += fv * cx_f[d];
                        uy += fv * cy_f[d];
                    }
                    let inv_rho = 1.0 / rho;
                    ux *= inv_rho;
                    uy *= inv_rho;
                    ux_arr[idx] = ux;
                    uy_arr[idx] = uy;
                    let u2 = ux * ux + uy * uy;
                    for d in 0..9 {
                        let cu = ux * cx_f[d] + uy * cy_f[d];
                        let feq = wt[d] * rho * (1.0 + 3.0 * cu + 4.5 * cu * cu - 1.5 * u2);
                        let fout = f[base + d] * (1.0 - omega) + feq * omega;
                        let n_idx = ((yi as isize + cy[d]) as usize) * nx + ((xi as isize + cx[d]) as usize);
                        if solid[n_idx] {
                            f_next[base + opp[d]] = fout;
                        } else {
                            f_next[n_idx * 9 + d] = fout;
                        }
                    }
                }
                idx += 1;
            }
        }
        let y_top = ny - 2;
        for xi in 1..nx - 1 {
            let c_idx = y_top * nx + xi;
            if !solid[c_idx] {
                let base = c_idx * 9;
                f_next[base + 7] -= 6.0 * (1.0 / 36.0) * u_lid;
                f_next[base + 8] += 6.0 * (1.0 / 36.0) * u_lid;
            }
        }
        f.copy_from_slice(&f_next);
    }

    let (mut ke_sum, mut mom_sum) = (0.0f64, 0.0f64);
    for yi in 1..ny - 1 {
        for xi in 1..nx - 1 {
            let idx = yi * nx + xi;
            if !solid[idx] {
                let (ux, uy) = (ux_arr[idx], uy_arr[idx]);
                ke_sum += ux * ux + uy * uy;
                mom_sum += ux + uy.abs();
            }
        }
    }
    println!(
        "{}\n{}",
        (ke_sum * 1_000_000.0 + 0.5).floor() as i64,
        (mom_sum * 100_000.0 + 0.5).floor() as i64
    );
}
