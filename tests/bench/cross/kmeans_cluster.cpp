#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {
constexpr int64_t MOD_V = 1000000007LL;
}

int main() {
    constexpr int n = 8192;
    constexpr int d = 8;
    constexpr int k = 16;

    uint64_t rng = 84848484ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    std::array<double, k * d> gt{};
    for (int c = 0; c < k * d; c++) {
        gt[c] = static_cast<double>((next_rng() % 1000LL) - 500LL) / 16.0;
    }

    std::vector<double> pts(n * d);
    std::vector<int> assign(n);
    for (int i = 0; i < n; i++) {
        int g = i & 15;
        for (int dim = 0; dim < d; dim++) {
            pts[i * d + dim] = gt[g * d + dim] + static_cast<double>((next_rng() % 129LL) - 64LL) / 32.0;
        }
    }

    std::array<double, k * d> cent{};
    std::array<double, k * d> sum_c{};
    std::array<int, k> cnt{};
    std::copy_n(pts.begin(), k * d, cent.begin());
    double final_inertia = 0.0;

    for (int it = 0; it < 25; it++) {
        sum_c.fill(0.0);
        cnt.fill(0);
        double inertia = 0.0;
        for (int i = 0; i < n; i++) {
            int pb = i * d;
            int best_c = 0;
            double best_d = 1.0e18;
            for (int c = 0; c < k; c++) {
                int cb = c * d;
                double dist = 0.0;
                for (int dim = 0; dim < d; dim++) {
                    double diff = pts[pb + dim] - cent[cb + dim];
                    dist += diff * diff;
                }
                if (dist < best_d) {
                    best_d = dist;
                    best_c = c;
                }
            }
            assign[i] = best_c;
            cnt[best_c]++;
            inertia += best_d;
            int cb = best_c * d;
            for (int dim = 0; dim < d; dim++) {
                sum_c[cb + dim] += pts[pb + dim];
            }
        }
        for (int c = 0; c < k; c++) {
            if (cnt[c] > 0) {
                double inv = 1.0 / static_cast<double>(cnt[c]);
                int cb = c * d;
                for (int dim = 0; dim < d; dim++) {
                    cent[cb + dim] = sum_c[cb + dim] * inv;
                }
            }
        }
        final_inertia = inertia;
    }

    int64_t ack = 0;
    for (int i = 0; i < n; i++) {
        ack = (ack * 31LL + static_cast<int64_t>(assign[i]) + 1LL) % MOD_V;
    }

    int64_t inertia_out = static_cast<int64_t>(std::floor(final_inertia + 0.5));
    std::printf("%lld\n%lld\n", static_cast<long long>(ack), static_cast<long long>(inertia_out));
    return 0;
}
