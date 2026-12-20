#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t n = 160;
    const int64_t nn = n * n;
    const int64_t rounds = 30;
    double *a = (double *)calloc((size_t)nn, sizeof(double));
    double *b = (double *)calloc((size_t)n, sizeof(double));
    double *y = (double *)calloc((size_t)n, sizeof(double));
    double *x = (double *)calloc((size_t)n, sizeof(double));
    if (!a || !b || !y || !x) return 1;

    double diag_sum = 0.0;
    double sol_sum = 0.0;
    int64_t r = 0;
    while (r < rounds) {
        int64_t i = 0;
        while (i < n) {
            b[i] = 1.0 + (double)((i + r) % 11) * 0.1;
            int64_t j = 0;
            while (j < i) {
                double v = (double)(((i * 31 + j * 17 + r * 13) % 29) - 14) * 0.002;
                a[i * n + j] = v;
                a[j * n + i] = v;
                j += 1;
            }
            a[i * n + i] = 10.0 + (double)((i * 7 + r * 3) % 19) * 0.1;
            i += 1;
        }

        i = 0;
        while (i < n) {
            int64_t row_i = i * n;
            int64_t j = 0;
            while (j < i) {
                int64_t row_j = j * n;
                double s = a[row_i + j];
                int64_t k = 0;
                while (k < j) {
                    s -= a[row_i + k] * a[row_j + k];
                    k += 1;
                }
                a[row_i + j] = s / a[row_j + j];
                j += 1;
            }
            double s = a[row_i + i];
            int64_t k = 0;
            while (k < i) {
                double v = a[row_i + k];
                s -= v * v;
                k += 1;
            }
            a[row_i + i] = sqrt(s);
            i += 1;
        }

        i = 0;
        while (i < n) {
            int64_t row_i = i * n;
            double s = b[i];
            int64_t k = 0;
            while (k < i) {
                s -= a[row_i + k] * y[k];
                k += 1;
            }
            y[i] = s / a[row_i + i];
            i += 1;
        }

        i = n - 1;
        while (i >= 0) {
            double s = y[i];
            int64_t k = i + 1;
            while (k < n) {
                s -= a[k * n + i] * x[k];
                k += 1;
            }
            x[i] = s / a[i * n + i];
            i -= 1;
        }

        i = 0;
        while (i < n) {
            diag_sum += a[i * n + i];
            sol_sum += fabs(x[i]);
            i += 1;
        }
        r += 1;
    }

    printf("%lld\n%lld\n", (long long)floor(diag_sum * 100.0 + 0.5), (long long)floor(sol_sum * 1000.0 + 0.5));
    free(a);
    free(b);
    free(y);
    free(x);
    return 0;
}
