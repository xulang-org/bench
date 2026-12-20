#include <cstdint>
#include <cstdio>
#include <functional>
#include <queue>
#include <vector>

int main() {
    std::priority_queue<int64_t, std::vector<int64_t>, std::greater<>> h;
    int64_t seed = 123456789;
    int64_t checksum = 0;

    for (int i = 0; i < 200000; ++i) {
        seed = (seed * 1664525 + 1013904223) % 2147483647;
        h.push(seed);
    }

    for (int i = 0; i < 100000; ++i) {
        const int64_t v = h.top();
        h.pop();
        checksum = (checksum * 31 + v) % 1000000007;
    }

    for (int i = 0; i < 100000; ++i) {
        seed = (seed * 1664525 + 1013904223) % 2147483647;
        h.push(seed);
    }

    while (!h.empty()) {
        const int64_t v = h.top();
        h.pop();
        checksum = (checksum * 31 + v) % 1000000007;
    }

    std::printf("%lld\n", static_cast<long long>(checksum));
    return 0;
}
