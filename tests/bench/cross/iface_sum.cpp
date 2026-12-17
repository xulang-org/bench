#include <cstdint>
#include <cstdio>

namespace {

struct Src {
    virtual int64_t val() const = 0;
    virtual ~Src() = default;
};

struct A : Src {
    int64_t x;
    explicit A(int64_t v) : x(v) {}
    int64_t val() const override { return x; }
};

struct B : Src {
    int64_t x;
    explicit B(int64_t v) : x(v) {}
    int64_t val() const override { return x * 2; }
};

}  // namespace

int main() {
    const A a(1);
    const B b(2);
    const Src* xs[2] = {&a, &b};
    int64_t s = 0;
    for (int64_t i = 0; i < 8000000; ++i) {
        s += xs[i & 1]->val();
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
