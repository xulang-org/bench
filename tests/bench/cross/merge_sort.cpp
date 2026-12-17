// Osprey (MIT): benchmarks/cases/mergesort; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// Top-down merge sort with alternating split and fresh growable vectors.
// 8 rounds x 2000 values; seed=1+131*t, rank-weighted modular checksum.
// Identical split/merge/push loops in all ports; see tests/bench/osprey/README.md.
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

int64_t hash_at(int64_t seed, int64_t i) {
    return (((seed + i) * 16807) % 2147483647 * 16807) % 2147483647;
}

std::vector<int64_t> merge(const std::vector<int64_t>& left,
                           const std::vector<int64_t>& right) {
    std::vector<int64_t> result;
    int64_t left_len = static_cast<int64_t>(left.size());
    int64_t right_len = static_cast<int64_t>(right.size());
    int64_t i = 0;
    int64_t j = 0;
    while (i < left_len && j < right_len) {
        if (right[static_cast<size_t>(j)] < left[static_cast<size_t>(i)]) {
            result.push_back(right[static_cast<size_t>(j)]);
            j += 1;
        } else {
            result.push_back(left[static_cast<size_t>(i)]);
            i += 1;
        }
    }
    while (i < left_len) {
        result.push_back(left[static_cast<size_t>(i)]);
        i += 1;
    }
    while (j < right_len) {
        result.push_back(right[static_cast<size_t>(j)]);
        j += 1;
    }
    return result;
}

std::vector<int64_t> merge_sort(const std::vector<int64_t>& xs) {
    int64_t n = static_cast<int64_t>(xs.size());
    if (n < 2) {
        std::vector<int64_t> result;
        int64_t i = 0;
        while (i < n) {
            result.push_back(xs[static_cast<size_t>(i)]);
            i += 1;
        }
        return result;
    }
    std::vector<int64_t> evens;
    std::vector<int64_t> odds;
    int64_t i = 0;
    while (i < n) {
        evens.push_back(xs[static_cast<size_t>(i)]);
        i += 2;
    }
    i = 1;
    while (i < n) {
        odds.push_back(xs[static_cast<size_t>(i)]);
        i += 2;
    }
    std::vector<int64_t> left = merge_sort(evens);
    std::vector<int64_t> right = merge_sort(odds);
    return merge(left, right);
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
        std::vector<int64_t> sorted = merge_sort(xs);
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
