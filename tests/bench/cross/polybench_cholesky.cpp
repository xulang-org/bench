#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t N = 160;
constexpr int64_t NN = N * N;
constexpr int64_t ROUNDS = 30;

}  // namespace

int main() {
    std::vector<double> a(static_cast<size_t>(NN), 0.0);
    std::vector<double> b(static_cast<size_t>(N), 0.0);
    std::vector<double> y(static_cast<size_t>(N), 0.0);
    std::vector<double> x(static_cast<size_t>(N), 0.0);

    double diag_sum = 0.0;
    double sol_sum = 0.0;
    for (int64_t r = 0; r < ROUNDS; ++r) {
        for (int64_t i = 0; i < N; ++i) {
            b[static_cast<size_t>(i)] = 1.0 + static_cast<double>((i + r) % 11) * 0.1;
            for (int64_t j = 0; j < i; ++j) {
                double v = static_cast<double>(((i * 31 + j * 17 + r * 13) % 29) - 14) * 0.002;
                a[static_cast<size_t>(i * N + j)] = v;
                a[static_cast<size_t>(j * N + i)] = v;
            }
            a[static_cast<size_t>(i * N + i)] = 10.0 + static_cast<double>((i * 7 + r * 3) % 19) * 0.1;
        }

        for (int64_t i = 0; i < N; ++i) {
            size_t row_i = static_cast<size_t>(i * N);
            for (int64_t j = 0; j < i; ++j) {
                size_t row_j = static_cast<size_t>(j * N);
                double s = a[row_i + static_cast<size_t>(j)];
                for (int64_t k = 0; k < j; ++k) {
                    auto uk = static_cast<size_t>(k);
                    s -= a[row_i + uk] * a[row_j + uk];
                }
                a[row_i + static_cast<size_t>(j)] = s / a[row_j + static_cast<size_t>(j)];
            }
            double s = a[row_i + static_cast<size_t>(i)];
            for (int64_t k = 0; k < i; ++k) {
                double v = a[row_i + static_cast<size_t>(k)];
                s -= v * v;
            }
            a[row_i + static_cast<size_t>(i)] = std::sqrt(s);
        }

        for (int64_t i = 0; i < N; ++i) {
            size_t row_i = static_cast<size_t>(i * N);
            double s = b[static_cast<size_t>(i)];
            for (int64_t k = 0; k < i; ++k) {
                auto uk = static_cast<size_t>(k);
                s -= a[row_i + uk] * y[uk];
            }
            y[static_cast<size_t>(i)] = s / a[row_i + static_cast<size_t>(i)];
        }

        for (int64_t i = N - 1; i >= 0; --i) {
            double s = y[static_cast<size_t>(i)];
            for (int64_t k = i + 1; k < N; ++k) {
                auto uk = static_cast<size_t>(k);
                s -= a[uk * static_cast<size_t>(N) + static_cast<size_t>(i)] * x[uk];
            }
            x[static_cast<size_t>(i)] = s / a[static_cast<size_t>(i * N + i)];
        }

        for (int64_t i = 0; i < N; ++i) {
            auto ui = static_cast<size_t>(i);
            diag_sum += a[ui * static_cast<size_t>(N) + ui];
            sol_sum += std::fabs(x[ui]);
        }
    }

    std::printf("%lld\n%lld\n",
                static_cast<long long>(std::floor(diag_sum * 100.0 + 0.5)),
                static_cast<long long>(std::floor(sol_sum * 1000.0 + 0.5)));
    return 0;
}
