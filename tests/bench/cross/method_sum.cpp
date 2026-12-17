#include <cstdint>
#include <cstdio>

namespace {

struct Acc {
    int64_t n = 0;

    void add(int64_t x) {
        n += x;
    }
};

}  // namespace

int main(int argc, char** argv) {
    (void)argv;
    int64_t limit = 8000000;
    if (argc > 1000) {
        limit -= static_cast<int64_t>(argc);
    }
    Acc a;
    int64_t i = 0;
    while (i < limit) {
        a.add(i & 7);
        i += 1;
    }
    std::printf("%lld\n", static_cast<long long>(a.n));
    return 0;
}
