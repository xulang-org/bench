// Osprey (MIT): benchmarks/cases/wordfreq; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
// String-keyed frequency map, 200000 tokens, deterministic seed=1.
// Every token performs a map lookup followed by an update (not an indexed counter).
// Eight immutable ASCII keys; weighted final counts; see tests/bench/osprey/README.md.
#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>
#include <unordered_map>
#include <utility>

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

}  // namespace

int main() {
    std::unordered_map<std::string, int64_t> counts;
    int64_t i = 0;
    while (i < 200000) {
        std::string w(word(hash_at(1, i) % 8));
        auto it = counts.find(w);
        int64_t count = (it != counts.end()) ? it->second : 0;
        counts.insert_or_assign(std::move(w), count + 1);
        i += 1;
    }
    int64_t result = 0;
    i = 0;
    while (i < 8) {
        auto it = counts.find(std::string(word(i)));
        int64_t count = (it != counts.end()) ? it->second : 0;
        result += (i + 1) * count;
        i += 1;
    }
    std::printf("%lld\n", static_cast<long long>(result));
    return 0;
}
