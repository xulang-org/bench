#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

struct SciRandom {
    std::array<int64_t, 17> m{};
    int idx_i = 4;
    int idx_j = 16;

    explicit SciRandom(int64_t seed) {
        constexpr int64_t m1 = 2147483647;
        constexpr int64_t m2 = 65536;
        int64_t jseed = seed < 0 ? -seed : seed;
        if (jseed > m1) jseed = m1;
        if ((jseed % 2) == 0) jseed--;
        constexpr int64_t k0 = 9069 % m2;
        constexpr int64_t k1 = 9069 / m2;
        int64_t j0 = jseed % m2;
        int64_t j1 = jseed / m2;
        for (int iloop = 0; iloop < 17; iloop++) {
            jseed = j0 * k0;
            j1 = (jseed / m2 + j0 * k1 + j1 * k0) % (m2 / 2);
            j0 = jseed % m2;
            m[iloop] = j0 + m2 * j1;
        }
    }

    double next_double() {
        constexpr int64_t m1 = 2147483647;
        constexpr double dm1 = 1.0 / 2147483647.0;
        int64_t k = m[idx_i] - m[idx_j];
        if (k < 0) k += m1;
        m[idx_j] = k;
        idx_i = (idx_i == 0) ? 16 : (idx_i - 1);
        idx_j = (idx_j == 0) ? 16 : (idx_j - 1);
        return dm1 * static_cast<double>(k);
    }
};

int main() {
    constexpr int n = 10000;
    constexpr int nz = 50000;
    constexpr int nr = 5;
    SciRandom rng(101010);

    std::vector<double> x(n);
    std::vector<double> y(n, 0.0);
    std::vector<double> val(nz);
    std::vector<int> col(nz);
    std::vector<int> row(n + 1, 0);

    for (int i = 0; i < n; i++) {
        x[i] = rng.next_double();
    }
    for (int i = 0; i < nz; i++) {
        val[i] = rng.next_double();
    }
    for (int r = 0; r < n; r++) {
        int row_r = row[r];
        row[r + 1] = row_r + nr;
        int step = r / nr;
        if (step < 1) step = 1;
        for (int j = 0; j < nr; j++) {
            col[row_r + j] = (j * step) % n;
        }
    }

    double acc = 0.0;
    for (int rep = 0; rep < 500; rep++) {
        for (int r = 0; r < n; r++) {
            double s = 0.0;
            int end = row[r + 1];
            for (int ii = row[r]; ii < end; ii++) {
                s += x[col[ii]] * val[ii];
            }
            y[r] = s;
        }
        acc += y[rep % n];
    }

    double total = acc;
    for (int i = 0; i < n; i++) {
        total += y[i];
    }
    std::printf("%lld\n", static_cast<long long>(std::floor(total * 1000.0 + 0.5)));
    return 0;
}
