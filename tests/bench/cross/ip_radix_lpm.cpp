#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_PREFIXES = 16384;
constexpr int N_LOOKUPS = 400000;
constexpr int MAX_NODES = 262144;

}  // namespace

int main() {
    std::vector<int32_t> ch0(MAX_NODES, -1);
    std::vector<int32_t> ch1(MAX_NODES, -1);
    std::vector<int32_t> nhop(MAX_NODES, -1);
    int32_t n_nodes = 1;
    int64_t rng = 77553311;

    for (int pi = 0; pi < N_PREFIXES; ++pi) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t hi = rng & 65535;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t lo = rng & 65535;
        int64_t ip = (hi << 16) | lo;
        int plen = 8 + static_cast<int>((rng >> 16) % 25);
        int32_t hop = 1 + (pi & 1023);
        int32_t cur = 0;
        int limit = 32 - plen;
        for (int b = 31; b >= limit; --b) {
            auto ucur = static_cast<size_t>(cur);
            if (((ip >> b) & 1) == 0) {
                if (ch0[ucur] == -1) ch0[ucur] = n_nodes++;
                cur = ch0[ucur];
            } else {
                if (ch1[ucur] == -1) ch1[ucur] = n_nodes++;
                cur = ch1[ucur];
            }
        }
        nhop[static_cast<size_t>(cur)] = hop;
    }

    int64_t matched = 0;
    int64_t ck = 0;
    for (int li = 0; li < N_LOOKUPS; ++li) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t hi = rng & 65535;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t lo = rng & 65535;
        int64_t ip = (hi << 16) | lo;
        if ((li % 100) == 0) {
            int plen = 12 + static_cast<int>((rng >> 16) % 17);
            int32_t hop = 1025 + ((li / 100) & 511);
            int32_t cur = 0;
            int limit = 32 - plen;
            for (int b = 31; b >= limit; --b) {
                auto ucur = static_cast<size_t>(cur);
                if (((ip >> b) & 1) == 0) {
                    if (ch0[ucur] == -1) ch0[ucur] = n_nodes++;
                    cur = ch0[ucur];
                } else {
                    if (ch1[ucur] == -1) ch1[ucur] = n_nodes++;
                    cur = ch1[ucur];
                }
            }
            nhop[static_cast<size_t>(cur)] = hop;
        }
        int32_t cur = 0;
        int32_t best_hop = -1;
        for (int b = 31; b >= 0 && cur != -1; --b) {
            auto ucur = static_cast<size_t>(cur);
            if (nhop[ucur] != -1) best_hop = nhop[ucur];
            cur = (((ip >> b) & 1) == 0) ? ch0[ucur] : ch1[ucur];
        }
        if (cur != -1 && nhop[static_cast<size_t>(cur)] != -1) {
            best_hop = nhop[static_cast<size_t>(cur)];
        }
        if (best_hop != -1) {
            ++matched;
            ck = (ck * 31 + best_hop) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(matched),
                static_cast<long long>(ck));
    return 0;
}
