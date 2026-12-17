#include <cstdint>
#include <cstdio>

int main() {
    double s = 0.0;
    for (int64_t i = 0; i < 20000000; ++i) {
        s += static_cast<double>(i & 1023);
    }
    std::printf("%lld\n", static_cast<long long>(static_cast<int64_t>(s)));
    return 0;
}
