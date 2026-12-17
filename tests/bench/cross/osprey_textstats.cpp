// Osprey (MIT): benchmarks/cases/textstats; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
#include <cstdint>
#include <cstdio>
#include <string_view>

namespace {

int64_t hash_at(int64_t seed, int64_t i) {
    return (((seed + i) * 16807) % 2147483647 * 16807) % 2147483647;
}

std::string_view word(int64_t k) {
    if (k == 0) { return "the"; }
    if (k == 1) { return "quick"; }
    if (k == 2) { return "brown"; }
    if (k == 3) { return "fox"; }
    if (k == 4) { return "jumps"; }
    if (k == 5) { return "over"; }
    if (k == 6) { return "lazy"; }
    return "dog";
}

int64_t score(std::string_view w) {
    int64_t result = static_cast<int64_t>(w.size());
    if (w.find('o') != std::string_view::npos) { result += 7; }
    if (w.starts_with('t')) { result += 3; }
    return result;
}

}  // namespace

int main() {
    int64_t result = 0;
    int64_t i = 0;
    while (i < 200000) {
        result += score(word(hash_at(1, i) % 8));
        i += 1;
    }
    std::printf("%lld\n", static_cast<long long>(result));
    return 0;
}
