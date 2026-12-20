#include <cstdint>
#include <cstdio>
#include <unordered_map>

int main() {
    std::unordered_map<int64_t, int64_t> m;
    for (int64_t i = 0; i < 200000; ++i) {
        m[i] = 1;
    }
    int64_t s = 0;
    for (int64_t i = 0; i < 200000; ++i) {
        const auto it = m.find(i);
        s += (it != m.end() ? it->second : 0) + i;
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
