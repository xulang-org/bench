// Osprey (MIT): benchmarks/cases/pascal; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Unmemoised Pascal recursion: binomial coefficient C(27,13).
#include <cstdint>
#include <cstdio>

namespace {

int64_t binom(int64_t n, int64_t k) {
    if (k == 0) { return 1; }
    if (k == n) { return 1; }
    return binom(n - 1, k - 1) + binom(n - 1, k);
}

}  // namespace

int main() {
    int64_t result = binom(27, 13);
    std::printf("%lld\n", static_cast<long long>(result));
    return 0;
}
