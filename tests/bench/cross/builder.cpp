#include <cstdint>
#include <cstdio>
#include <string>

int main() {
    std::string b;
    b.reserve(64);
    for (int64_t i = 0; i < 100000; ++i) {
        b.push_back(static_cast<char>(48 + (i % 10)));
    }
    int64_t c = 0;
    for (unsigned char ch : b) {
        c += ch;
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(c), static_cast<long long>(b.size()));
    return 0;
}
