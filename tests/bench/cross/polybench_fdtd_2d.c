#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t nx = 128;
    const int64_t ny = 128;
    const int64_t nn = nx * ny;
    const int64_t tmax = 180;
    const double inv_nn = 1.0 / (double)nn;

    double *ex = (double *)malloc((size_t)nn * sizeof(double));
    double *ey = (double *)malloc((size_t)nn * sizeof(double));
    double *hz = (double *)malloc((size_t)nn * sizeof(double));
    if (!ex || !ey || !hz) return 1;

    int64_t i = 0;
    while (i < nx) {
        int64_t j = 0;
        while (j < ny) {
            int64_t idx = i * ny + j;
            ex[idx] = (double)(i * (j + 1)) * inv_nn;
            ey[idx] = (double)(i * (j + 2)) * inv_nn;
            hz[idx] = (double)(i * (j + 3)) * inv_nn;
            j += 1;
        }
        i += 1;
    }

    int64_t t = 0;
    while (t < tmax) {
        double ft = (double)t * 0.01;
        int64_t j = 0;
        while (j < ny) {
            ey[j] = ft;
            j += 1;
        }
        i = 1;
        while (i < nx) {
            int64_t base = i * ny;
            int64_t prev = base - ny;
            j = 0;
            while (j < ny) {
                ey[base + j] -= 0.5 * (hz[base + j] - hz[prev + j]);
                j += 1;
            }
            i += 1;
        }
        i = 0;
        while (i < nx) {
            int64_t base = i * ny;
            j = 1;
            while (j < ny) {
                ex[base + j] -= 0.5 * (hz[base + j] - hz[base + j - 1]);
                j += 1;
            }
            i += 1;
        }
        i = 0;
        while (i < nx - 1) {
            int64_t base = i * ny;
            int64_t nxt = base + ny;
            j = 0;
            while (j < ny - 1) {
                hz[base + j] -= 0.7 * (ex[base + j + 1] - ex[base + j] + ey[nxt + j] - ey[base + j]);
                j += 1;
            }
            i += 1;
        }
        t += 1;
    }

    double e_energy = 0.0;
    double hz_abs = 0.0;
    int64_t k = 0;
    while (k < nn) {
        e_energy += ex[k] * ex[k] + ey[k] * ey[k];
        hz_abs += fabs(hz[k]);
        k += 1;
    }
    printf("%lld\n%lld\n", (long long)floor(e_energy * 100.0 + 0.5), (long long)floor(hz_abs * 100.0 + 0.5));
    free(ex);
    free(ey);
    free(hz);
    return 0;
}
