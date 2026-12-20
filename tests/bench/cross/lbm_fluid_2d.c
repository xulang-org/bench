#include <inttypes.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(void) {
    const int nx = 64, ny = 64, nc = 64 * 64, steps = 140;
    const double omega = 1.0 / 0.8, u_lid = 0.08;
    const int cx[9] = {0, 1, 0, -1, 0, 1, -1, -1, 1};
    const int cy[9] = {0, 0, 1, 0, -1, 1, 1, -1, -1};
    const double cx_f[9] = {0, 1, 0, -1, 0, 1, -1, -1, 1};
    const double cy_f[9] = {0, 0, 1, 0, -1, 1, 1, -1, -1};
    const int opp[9] = {0, 3, 4, 1, 2, 7, 8, 5, 6};
    const double wt[9] = {4.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0};

    int *solid = (int *)calloc((size_t)nc, sizeof(int));
    double *f = (double *)malloc((size_t)nc * 9 * sizeof(double));
    double *f_next = (double *)malloc((size_t)nc * 9 * sizeof(double));
    double *ux_arr = (double *)calloc((size_t)nc, sizeof(double));
    double *uy_arr = (double *)calloc((size_t)nc, sizeof(double));

    for (int y = 0; y < ny; y++) {
        for (int x = 0; x < nx; x++) {
            int idx = y * nx + x;
            int dx = x - 24, dy = y - 28;
            if (x == 0 || x == nx - 1 || y == 0 || y == ny - 1 || (dx * dx + dy * dy <= 36)) {
                solid[idx] = 1;
            }
            for (int d = 0; d < 9; d++) {
                f[idx * 9 + d] = wt[d];
                f_next[idx * 9 + d] = wt[d];
            }
        }
    }

    for (int step = 0; step < steps; step++) {
        int idx = 0;
        for (int yi = 0; yi < ny; yi++) {
            for (int xi = 0; xi < nx; xi++) {
                if (!solid[idx]) {
                    double rho = 0.0, ux = 0.0, uy = 0.0;
                    int base = idx * 9;
                    for (int d = 0; d < 9; d++) {
                        double fv = f[base + d];
                        rho += fv;
                        ux += fv * cx_f[d];
                        uy += fv * cy_f[d];
                    }
                    double inv_rho = 1.0 / rho;
                    ux *= inv_rho;
                    uy *= inv_rho;
                    ux_arr[idx] = ux;
                    uy_arr[idx] = uy;
                    double u2 = ux * ux + uy * uy;
                    for (int d = 0; d < 9; d++) {
                        double cu = ux * cx_f[d] + uy * cy_f[d];
                        double feq = wt[d] * rho * (1.0 + 3.0 * cu + 4.5 * cu * cu - 1.5 * u2);
                        double fout = f[base + d] * (1.0 - omega) + feq * omega;
                        int n_idx = (yi + cy[d]) * nx + (xi + cx[d]);
                        if (solid[n_idx]) {
                            f_next[base + opp[d]] = fout;
                        } else {
                            f_next[n_idx * 9 + d] = fout;
                        }
                    }
                }
                idx++;
            }
        }
        int y_top = ny - 2;
        for (int xi = 1; xi < nx - 1; xi++) {
            int c_idx = y_top * nx + xi;
            if (!solid[c_idx]) {
                int base = c_idx * 9;
                f_next[base + 7] -= 6.0 * (1.0 / 36.0) * u_lid;
                f_next[base + 8] += 6.0 * (1.0 / 36.0) * u_lid;
            }
        }
        memcpy(f, f_next, (size_t)nc * 9 * sizeof(double));
    }

    double ke_sum = 0.0, mom_sum = 0.0;
    for (int yi = 1; yi < ny - 1; yi++) {
        for (int xi = 1; xi < nx - 1; xi++) {
            int idx = yi * nx + xi;
            if (!solid[idx]) {
                double ux = ux_arr[idx], uy = uy_arr[idx];
                ke_sum += ux * ux + uy * uy;
                mom_sum += ux + fabs(uy);
            }
        }
    }
    printf("%" PRId64 "\n%" PRId64 "\n",
           (int64_t)floor(ke_sum * 1000000.0 + 0.5),
           (int64_t)floor(mom_sum * 100000.0 + 0.5));
    free(solid); free(f); free(f_next); free(ux_arr); free(uy_arr);
    return 0;
}
