#include <array>
#include <cstdint>
#include <cstdio>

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
    SciRandom rng(113);
    int64_t under = 0;
    for (int i = 0; i < 5000000; i++) {
        double x = rng.next_double();
        double y = rng.next_double();
        if (x * x + y * y <= 1.0) {
            under++;
        }
    }
    std::printf("%lld\n", static_cast<long long>(under));
    return 0;
}
