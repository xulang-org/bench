#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>

int main() {
    constexpr std::string_view kChunk = "0123456789";
    std::string s;
    for (int64_t i = 0; i < 100000; ++i) {
        s.append(kChunk);
    }
    int64_t c = 0;
    for (unsigned char ch : s) {
        c += ch;
    }
    std::printf("%lld\n", static_cast<long long>(c));
    std::printf("%lld\n", static_cast<long long>(s.size()));
    return 0;
}
