#include <cstdint>
#include <cstdio>

namespace {

int64_t fib(int64_t n) {
    if (n == 0) {
        return 0;
    }
    if (n == 1) {
        return 1;
    }
    return fib(n - 1) + fib(n - 2);
}

}  // namespace

int main(int argc, char** argv) {
    (void)argv;
    int64_t n = 34;
    if (argc > 1000) {
        n -= 1;
    }
    std::printf("%lld\n", static_cast<long long>(fib(n)));
    return 0;
}
