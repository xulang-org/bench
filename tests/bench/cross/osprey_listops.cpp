// Osprey (MIT): benchmarks/cases/listops; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

int64_t hash_at(int64_t seed, int64_t i) {
    return (((seed + i) * 16807) % 2147483647 * 16807) % 2147483647;
}

int64_t sum_list(const std::vector<int64_t>& xs, int64_t i) {
    if (i == static_cast<int64_t>(xs.size())) { return 0; }
    return xs[static_cast<size_t>(i)] + sum_list(xs, i + 1);
}

int64_t below_list(const std::vector<int64_t>& xs, int64_t i) {
    if (i == static_cast<int64_t>(xs.size())) { return 0; }
    int64_t add = xs[static_cast<size_t>(i)] < 500 ? 1 : 0;
    return add + below_list(xs, i + 1);
}

}  // namespace

int main() {
    int64_t total = 0;
    int64_t t = 0;
    while (t < 8) {
        std::vector<int64_t> xs;
        int64_t i = 0;
        while (i < 4000) {
            xs.push_back(hash_at(1 + t * 131, i) % 1000);
            i += 1;
        }
        total = (total + sum_list(xs, 0) + below_list(xs, 0)) % 1000000007;
        t += 1;
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
