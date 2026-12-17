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
    constexpr int n = 100;
    SciRandom rng(101010);
    std::vector<double> g(n * n);
    for (int i = 0; i < n * n; i++) {
        g[i] = rng.next_double();
    }

    constexpr double omega = 1.25;
    constexpr double omega_over_four = omega * 0.25;
    constexpr double one_minus_omega = 1.0 - omega;
    for (int p = 0; p < 500; p++) {
        for (int i = 1; i < n - 1; i++) {
            int row = i * n;
            int up = (i - 1) * n;
            int dn = (i + 1) * n;
            for (int j = 1; j < n - 1; j++) {
                g[row + j] = omega_over_four * (g[up + j] + g[dn + j] + g[row + j - 1] + g[row + j + 1]) + one_minus_omega * g[row + j];
            }
        }
    }

    double total = 0.0;
    for (int i = 0; i < n * n; i++) {
        total += g[i];
    }
    std::printf("%lld\n", static_cast<long long>(std::floor(total * 1000.0 + 0.5)));
    return 0;
}
