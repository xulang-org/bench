#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int NX = 64;
constexpr int NY = 64;
constexpr int NC = NX * NY;
constexpr int STEPS = 140;
constexpr double OMEGA = 1.0 / 0.8;
constexpr double U_LID = 0.08;

constexpr std::array<int, 9> CX = {0, 1, 0, -1, 0, 1, -1, -1, 1};
constexpr std::array<int, 9> CY = {0, 0, 1, 0, -1, 1, 1, -1, -1};
constexpr std::array<double, 9> CX_F = {0, 1, 0, -1, 0, 1, -1, -1, 1};
constexpr std::array<double, 9> CY_F = {0, 0, 1, 0, -1, 1, 1, -1, -1};
constexpr std::array<int, 9> OPP = {0, 3, 4, 1, 2, 7, 8, 5, 6};
constexpr std::array<double, 9> WT = {
    4.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0,
    1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0
};

}  // namespace

int main() {
    std::vector<int> solid(NC, 0);
    std::vector<double> f(static_cast<size_t>(NC) * 9);
    std::vector<double> f_next(static_cast<size_t>(NC) * 9);
    std::vector<double> ux_arr(NC, 0.0);
    std::vector<double> uy_arr(NC, 0.0);

    for (int y = 0; y < NY; ++y) {
        for (int x = 0; x < NX; ++x) {
            auto idx = static_cast<size_t>(y * NX + x);
            int dx = x - 24;
            int dy = y - 28;
            if (x == 0 || x == NX - 1 || y == 0 || y == NY - 1 || (dx * dx + dy * dy <= 36)) {
                solid[idx] = 1;
            }
            for (size_t d = 0; d < 9; ++d) {
                f[idx * 9 + d] = WT[d];
                f_next[idx * 9 + d] = WT[d];
            }
        }
    }

    for (int step = 0; step < STEPS; ++step) {
        size_t idx = 0;
        for (int yi = 0; yi < NY; ++yi) {
            for (int xi = 0; xi < NX; ++xi) {
                if (!solid[idx]) {
                    double rho = 0.0;
                    double ux = 0.0;
                    double uy = 0.0;
                    size_t base = idx * 9;
                    for (size_t d = 0; d < 9; ++d) {
                        double fv = f[base + d];
                        rho += fv;
                        ux += fv * CX_F[d];
                        uy += fv * CY_F[d];
                    }
                    double inv_rho = 1.0 / rho;
                    ux *= inv_rho;
                    uy *= inv_rho;
                    ux_arr[idx] = ux;
                    uy_arr[idx] = uy;
                    double u2 = ux * ux + uy * uy;
                    for (size_t d = 0; d < 9; ++d) {
                        double cu = ux * CX_F[d] + uy * CY_F[d];
                        double feq = WT[d] * rho * (1.0 + 3.0 * cu + 4.5 * cu * cu - 1.5 * u2);
                        double fout = f[base + d] * (1.0 - OMEGA) + feq * OMEGA;
                        auto n_idx = static_cast<size_t>((yi + CY[d]) * NX + (xi + CX[d]));
                        if (solid[n_idx]) {
                            f_next[base + static_cast<size_t>(OPP[d])] = fout;
                        } else {
                            f_next[n_idx * 9 + d] = fout;
                        }
                    }
                }
                ++idx;
            }
        }
        int y_top = NY - 2;
        for (int xi = 1; xi < NX - 1; ++xi) {
            auto c_idx = static_cast<size_t>(y_top * NX + xi);
            if (!solid[c_idx]) {
                size_t base = c_idx * 9;
                f_next[base + 7] -= 6.0 * (1.0 / 36.0) * U_LID;
                f_next[base + 8] += 6.0 * (1.0 / 36.0) * U_LID;
            }
        }
        std::copy(f_next.begin(), f_next.end(), f.begin());
    }

    double ke_sum = 0.0;
    double mom_sum = 0.0;
    for (int yi = 1; yi < NY - 1; ++yi) {
        for (int xi = 1; xi < NX - 1; ++xi) {
            auto idx = static_cast<size_t>(yi * NX + xi);
            if (!solid[idx]) {
                double ux = ux_arr[idx];
                double uy = uy_arr[idx];
                ke_sum += ux * ux + uy * uy;
                mom_sum += ux + std::fabs(uy);
            }
        }
    }

    std::printf("%lld\n%lld\n",
                static_cast<long long>(std::floor(ke_sum * 1000000.0 + 0.5)),
                static_cast<long long>(std::floor(mom_sum * 100000.0 + 0.5)));
    return 0;
}
