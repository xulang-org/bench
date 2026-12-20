#include <algorithm>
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
    std::vector<double> a0(n * n);
    std::vector<double> a(n * n);
    std::array<int64_t, 100> piv{};
    for (int i = 0; i < n * n; i++) {
        a0[i] = rng.next_double();
    }

    double lu_acc = 0.0;
    int64_t piv_chk = 0;
    for (int rep = 0; rep < 30; rep++) {
        std::copy(a0.begin(), a0.end(), a.begin());
        for (int j = 0; j < n; j++) {
            int jp = j;
            double t = std::abs(a[j * n + j]);
            for (int i = j + 1; i < n; i++) {
                double ab = std::abs(a[i * n + j]);
                if (ab > t) {
                    jp = i;
                    t = ab;
                }
            }
            piv[j] = jp;
            if (jp != j) {
                for (int k = 0; k < n; k++) {
                    std::swap(a[j * n + k], a[jp * n + k]);
                }
            }
            if (j < n - 1) {
                double recp = 1.0 / a[j * n + j];
                for (int k = j + 1; k < n; k++) {
                    a[k * n + j] *= recp;
                }
                for (int ii = j + 1; ii < n; ii++) {
                    double aii = a[ii * n + j];
                    for (int jj = j + 1; jj < n; jj++) {
                        a[ii * n + jj] -= aii * a[j * n + jj];
                    }
                }
            }
        }
        for (int i = 0; i < n * n; i++) {
            lu_acc += std::abs(a[i]);
        }
        int64_t ps = 0;
        for (int i = 0; i < n; i++) {
            ps += piv[i];
        }
        piv_chk = (piv_chk + ps) % 1000000007;
    }
    int64_t ans = static_cast<int64_t>(std::floor(lu_acc * 100.0 + 0.5)) + piv_chk;
    std::printf("%lld\n", static_cast<long long>(ans));
    return 0;
}
