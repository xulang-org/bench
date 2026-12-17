#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t NX = 128;
constexpr int64_t NY = 128;
constexpr int64_t NN = NX * NY;
constexpr int64_t TMAX = 180;
constexpr double INV_NN = 1.0 / static_cast<double>(NN);

}  // namespace

int main() {
    std::vector<double> ex(static_cast<size_t>(NN));
    std::vector<double> ey(static_cast<size_t>(NN));
    std::vector<double> hz(static_cast<size_t>(NN));

    for (int64_t i = 0; i < NX; ++i) {
        for (int64_t j = 0; j < NY; ++j) {
            auto idx = static_cast<size_t>(i * NY + j);
            ex[idx] = static_cast<double>(i * (j + 1)) * INV_NN;
            ey[idx] = static_cast<double>(i * (j + 2)) * INV_NN;
            hz[idx] = static_cast<double>(i * (j + 3)) * INV_NN;
        }
    }

    for (int64_t t = 0; t < TMAX; ++t) {
        double ft = static_cast<double>(t) * 0.01;
        for (int64_t j = 0; j < NY; ++j) {
            ey[static_cast<size_t>(j)] = ft;
        }
        for (int64_t i = 1; i < NX; ++i) {
            size_t base = static_cast<size_t>(i * NY);
            size_t prev = base - static_cast<size_t>(NY);
            for (int64_t j = 0; j < NY; ++j) {
                auto uj = static_cast<size_t>(j);
                ey[base + uj] -= 0.5 * (hz[base + uj] - hz[prev + uj]);
            }
        }
        for (int64_t i = 0; i < NX; ++i) {
            size_t base = static_cast<size_t>(i * NY);
            for (int64_t j = 1; j < NY; ++j) {
                auto uj = static_cast<size_t>(j);
                ex[base + uj] -= 0.5 * (hz[base + uj] - hz[base + uj - 1]);
            }
        }
        for (int64_t i = 0; i < NX - 1; ++i) {
            size_t base = static_cast<size_t>(i * NY);
            size_t nxt = base + static_cast<size_t>(NY);
            for (int64_t j = 0; j < NY - 1; ++j) {
                auto uj = static_cast<size_t>(j);
                hz[base + uj] -= 0.7 * (ex[base + uj + 1] - ex[base + uj] +
                                        ey[nxt + uj] - ey[base + uj]);
            }
        }
    }

    double e_energy = 0.0;
    double hz_abs = 0.0;
    for (size_t k = 0; k < static_cast<size_t>(NN); ++k) {
        e_energy += ex[k] * ex[k] + ey[k] * ey[k];
        hz_abs += std::fabs(hz[k]);
    }

    std::printf("%lld\n%lld\n",
                static_cast<long long>(std::floor(e_energy * 100.0 + 0.5)),
                static_cast<long long>(std::floor(hz_abs * 100.0 + 0.5)));
    return 0;
}
