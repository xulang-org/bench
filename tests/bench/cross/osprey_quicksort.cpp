// Osprey (MIT): benchmarks/cases/quicksort; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Osprey first-element-pivot quicksort; two partition passes and fresh vectors.
// 8 rounds x 2000 values; seed=1+131*t, rank-weighted modular checksum.
// Identical partition/concatenate/push loops in all ports; see tests/bench/osprey/README.md.
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

int64_t hash_at(int64_t seed, int64_t i) {
    return (((seed + i) * 16807) % 2147483647 * 16807) % 2147483647;
}

std::vector<int64_t> quicksort(const std::vector<int64_t>& xs) {
    if (xs.empty()) { return {}; }
    int64_t n = static_cast<int64_t>(xs.size());
    int64_t pivot = xs[0];
    std::vector<int64_t> below;
    std::vector<int64_t> at_least;
    int64_t i = 1;
    while (i < n) {
        if (xs[static_cast<size_t>(i)] < pivot) {
            below.push_back(xs[static_cast<size_t>(i)]);
        }
        i += 1;
    }
    i = 1;
    while (i < n) {
        if (xs[static_cast<size_t>(i)] >= pivot) {
            at_least.push_back(xs[static_cast<size_t>(i)]);
        }
        i += 1;
    }
    std::vector<int64_t> sorted = quicksort(below);
    sorted.push_back(pivot);
    std::vector<int64_t> right = quicksort(at_least);
    int64_t right_len = static_cast<int64_t>(right.size());
    i = 0;
    while (i < right_len) {
        sorted.push_back(right[static_cast<size_t>(i)]);
        i += 1;
    }
    return sorted;
}

}  // namespace

int main() {
    int64_t total = 0;
    int64_t t = 0;
    while (t < 8) {
        std::vector<int64_t> xs;
        int64_t i = 0;
        while (i < 2000) {
            xs.push_back(hash_at(1 + t * 131, i) % 100000);
            i += 1;
        }
        std::vector<int64_t> sorted = quicksort(xs);
        int64_t weight = 0;
        int64_t sorted_len = static_cast<int64_t>(sorted.size());
        i = 0;
        while (i < sorted_len) {
            weight = (weight + sorted[static_cast<size_t>(i)] * (i + 1)) % 1000000007;
            i += 1;
        }
        total = (total + weight) % 1000000007;
        t += 1;
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
