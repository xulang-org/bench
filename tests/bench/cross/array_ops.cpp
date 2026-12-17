#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    std::vector<int64_t> a;
    for (int64_t i = 0; i < 2000000; ++i) {
        a.push_back(i);
    }
    int64_t s = 0;
    for (int64_t v : a) {
        s += v & 7;
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
