#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr int64_t n = 250;
    constexpr size_t nn = static_cast<size_t>(n * n);
    std::vector<int64_t> a(nn);
    std::vector<int64_t> b(nn);
    std::vector<int64_t> c(nn, 0);

    for (int64_t i = 0; i < n; ++i) {
        for (int64_t j = 0; j < n; ++j) {
            const size_t idx = static_cast<size_t>(i * n + j);
            a[idx] = (i * 31 + j * 7) & 1023;
            b[idx] = (i * 17 + j * 13) & 1023;
        }
    }

    for (int64_t i = 0; i < n; ++i) {
        for (int64_t k = 0; k < n; ++k) {
            const int64_t aik = a[static_cast<size_t>(i * n + k)];
            for (int64_t j = 0; j < n; ++j) {
                c[static_cast<size_t>(i * n + j)] += aik * b[static_cast<size_t>(k * n + j)];
            }
        }
    }

    int64_t s = 0;
    for (size_t t = 0; t < nn; ++t) {
        s += c[t];
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
