#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>

int main() {
    constexpr int64_t total_len = 100000;
    constexpr std::string_view pat = "0123456789";
    std::string s;
    s.reserve(static_cast<size_t>(total_len));
    for (int64_t i = 0; i < 10000; ++i) {
        s.append(pat);
    }

    const std::string_view sv(s);
    int64_t hits = 0;
    for (int64_t k = 0; k < 20; ++k) {
        if (sv.find('9') != std::string_view::npos) {
            hits += 1;
        }
        if (sv.find("89012") != std::string_view::npos) {
            hits += 1;
        }
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(hits), static_cast<long long>(sv.size()));
    return 0;
}
