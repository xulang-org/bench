#include <cstdint>
#include <cstdio>

namespace {

int64_t bump(int64_t x) {
    return x + 1;
}

}  // namespace

int main() {
    int64_t (*f)(int64_t) = bump;
    int64_t s = 0;
    for (int64_t i = 0; i < 8000000; ++i) {
        s += f(i & 7);
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
