#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr int64_t n = 2000000;
    std::vector<int64_t> is_prime(static_cast<size_t>(n + 1), 1);
    is_prime[0] = 0;
    is_prime[1] = 0;
    for (int64_t p = 2; p * p <= n; ++p) {
        if (is_prime[static_cast<size_t>(p)] == 1) {
            for (int64_t j = p * p; j <= n; j += p) {
                is_prime[static_cast<size_t>(j)] = 0;
            }
        }
    }
    int64_t count = 0;
    int64_t total = 0;
    for (int64_t k = 2; k <= n; ++k) {
        if (is_prime[static_cast<size_t>(k)] == 1) {
            count += 1;
            total += k;
        }
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(count), static_cast<long long>(total));
    return 0;
}
