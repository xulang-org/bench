#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr int d0 = 64;
    constexpr int d1 = 128;
    constexpr int d2 = 64;
    constexpr int d3 = 16;

    uint64_t rng = 73737373ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    std::vector<double> w1(d1 * d0);
    std::array<double, d1> b1{};
    std::vector<double> w2(d2 * d1);
    std::array<double, d2> b2{};
    std::vector<double> w3(d3 * d2);
    std::array<double, d3> b3{};

    for (int k = 0; k < d1 * d0; k++) {
        w1[k] = static_cast<double>((next_rng() % 255LL) - 127LL) / 1024.0;
    }
    for (int k = 0; k < d1; k++) {
        b1[k] = static_cast<double>((next_rng() % 63LL) - 31LL) / 256.0;
    }
    for (int k = 0; k < d2 * d1; k++) {
        w2[k] = static_cast<double>((next_rng() % 255LL) - 127LL) / 1024.0;
    }
    for (int k = 0; k < d2; k++) {
        b2[k] = static_cast<double>((next_rng() % 63LL) - 31LL) / 256.0;
    }
    for (int k = 0; k < d3 * d2; k++) {
        w3[k] = static_cast<double>((next_rng() % 255LL) - 127LL) / 1024.0;
    }
    for (int k = 0; k < d3; k++) {
        b3[k] = static_cast<double>((next_rng() % 63LL) - 31LL) / 256.0;
    }

    std::array<double, d0> x{};
    std::array<double, d1> h1{};
    std::array<double, d2> h2{};
    int64_t cls_sum = 0;
    double logit_acc = 0.0;

    for (int smp = 0; smp < 2000; smp++) {
        for (int i = 0; i < d0; i++) {
            x[i] = static_cast<double>((next_rng() % 255LL) - 127LL) / 128.0;
        }
        for (int j = 0; j < d1; j++) {
            double s = b1[j];
            int base = j * d0;
            for (int i = 0; i < d0; i++) {
                s += x[i] * w1[base + i];
            }
            h1[j] = (s > 0.0) ? s : 0.0;
        }
        for (int j = 0; j < d2; j++) {
            double s = b2[j];
            int base = j * d1;
            for (int i = 0; i < d1; i++) {
                s += h1[i] * w2[base + i];
            }
            h2[j] = (s > 0.0) ? s : 0.0;
        }
        int best_c = 0;
        double best_v = -1.0e18;
        for (int j = 0; j < d3; j++) {
            double s = b3[j];
            int base = j * d2;
            for (int i = 0; i < d2; i++) {
                s += h2[i] * w3[base + i];
            }
            if (s > best_v) {
                best_v = s;
                best_c = j;
            }
        }
        cls_sum += best_c;
        logit_acc += std::fabs(best_v);
    }

    int64_t logit_out = static_cast<int64_t>(std::floor(logit_acc * 10.0 + 0.5));
    std::printf("%lld\n%lld\n", static_cast<long long>(cls_sum), static_cast<long long>(logit_out));
    return 0;
}
