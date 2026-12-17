#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

namespace {

void qsort_hoare(std::vector<int64_t>& a, int64_t low, int64_t high) {
    if (low >= high) return;
    const int64_t pivot = a[static_cast<size_t>((low + high) / 2)];
    int64_t i = low;
    int64_t j = high;
    while (i <= j) {
        while (a[static_cast<size_t>(i)] < pivot) ++i;
        while (a[static_cast<size_t>(j)] > pivot) --j;
        if (i <= j) {
            std::swap(a[static_cast<size_t>(i)], a[static_cast<size_t>(j)]);
            ++i;
            --j;
        }
    }
    if (low < j) qsort_hoare(a, low, j);
    if (i < high) qsort_hoare(a, i, high);
}

}  // namespace

int main() {
    int64_t checksum = 0;
    std::vector<int64_t> arr(100000);

    for (int round = 0; round < 5; ++round) {
        int64_t seed = 123456789 + static_cast<int64_t>(round) * 1013904223LL;
        for (size_t k = 0; k < 100000; ++k) {
            seed = (seed * 1664525 + 1013904223) % 2147483647;
            arr[k] = seed;
        }
        qsort_hoare(arr, 0, 99999);
        for (size_t i = 0; i < 100000; ++i) {
            checksum = (checksum * 31 + arr[i]) % 1000000007;
        }
    }

    std::printf("%lld\n", static_cast<long long>(checksum));
    return 0;
}
