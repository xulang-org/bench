#include <algorithm>
#include <cctype>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>
#include <vector>

int main() {
    constexpr std::string_view seed = "alpha,beta,gamma,delta;omega,phi,chi;lambda,mu,nu";
    const size_t base_len = seed.size() * 384;
    std::string base;
    base.reserve(base_len);
    for (int i = 0; i < 384; ++i) {
        base.append(seed);
    }

    int64_t total = 0;
    std::string s(base_len, '\0');
    std::string line;
    line.reserve(base_len + 256);
    std::vector<std::string_view> parts;
    parts.reserve(1024);

    for (int i = 0; i < 2500; ++i) {
        for (size_t k = 0; k < base_len; ++k) {
            s[k] = (base[k] == 'a') ? 'A' : base[k];
        }
        total += static_cast<int64_t>(base_len);

        parts.clear();
        const std::string_view sv(s);
        size_t pos = 0;
        while (pos < sv.size()) {
            const size_t next = sv.find(';', pos);
            const std::string_view part = (next == std::string_view::npos)
                ? sv.substr(pos)
                : sv.substr(pos, next - pos);
            parts.push_back(part);
            if (next == std::string_view::npos) {
                break;
            }
            pos = next + 1;
        }
        total += static_cast<int64_t>(parts.size());

        line.clear();
        for (size_t j = 0; j < parts.size(); ++j) {
            const std::string_view part = parts[j];
            total += static_cast<int64_t>(part.size());
            if (!part.empty() && part[0] == 'A') {
                total += 1;
            }
            for (char ch : part) {
                if (ch == 'a') {
                    total += 1;
                }
            }
            if (j > 0) {
                line.push_back('|');
            }
            line.append(part);
        }
        total += static_cast<int64_t>(line.size());

        const std::string_view lv(line);
        size_t first = 0;
        while (first < lv.size() && std::isspace(static_cast<unsigned char>(lv[first]))) {
            ++first;
        }
        size_t last = lv.size();
        while (last > first && std::isspace(static_cast<unsigned char>(lv[last - 1]))) {
            --last;
        }
        const size_t trimmed_len = last - first;

        const size_t read_n = std::min<size_t>(trimmed_len, 256);
        total += static_cast<int64_t>(read_n);
        const size_t rem = trimmed_len - read_n;
        if (rem > 0) {
            total += static_cast<int64_t>(rem);
        }
    }

    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
