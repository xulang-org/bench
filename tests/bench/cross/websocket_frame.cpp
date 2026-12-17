#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {
constexpr int64_t MOD_V = 1000000007LL;
}

int main() {
    std::array<int64_t, 80> s_fin{};
    std::array<int64_t, 80> s_op{};
    std::array<int64_t, 80> s_m0{};
    std::array<int64_t, 80> s_m1{};
    std::array<int64_t, 80> s_m2{};
    std::array<int64_t, 80> s_m3{};
    std::array<int64_t, 80> s_len{};
    std::array<int64_t, 80> s_seed{};

    uint64_t rng = 987654321ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    for (int i = 0; i < 80; i++) {
        int tier = i % 4;
        int64_t r = next_rng();
        int64_t ln;
        if (tier == 0) ln = 13 + (r % 90);
        else if (tier == 1) ln = 126 + (r % 300);
        else if (tier == 2) ln = 500 + (r % 1500);
        else ln = 2000 + (r % 2048);
        s_fin[i] = (i % 5) != 0 ? 1 : 0;
        s_op[i] = (i & 1) == 0 ? 2 : 1;
        s_m0[i] = (next_rng() >> 8) & 255;
        s_m1[i] = (next_rng() >> 8) & 255;
        s_m2[i] = (next_rng() >> 8) & 255;
        s_m3[i] = (next_rng() >> 8) & 255;
        s_seed[i] = (next_rng() >> 4) & 255;
        s_len[i] = ln;
    }

    std::vector<int64_t> wire;
    wire.reserve(262144);
    int64_t total_bytes = 0;
    int64_t ck = 0;

    for (int64_t rnd = 0; rnd < 180; rnd++) {
        wire.clear();
        for (int idx = 0; idx < 80; idx++) {
            int64_t fin = s_fin[idx];
            int64_t op = s_op[idx];
            int64_t ln = s_len[idx];
            int64_t seed = s_seed[idx];
            int64_t m0 = (s_m0[idx] + rnd) & 255;
            int64_t m1 = (s_m1[idx] + idx) & 255;
            int64_t m2 = s_m2[idx];
            int64_t m3 = s_m3[idx];

            wire.push_back(((fin & 1) << 7) | (op & 15));
            if (ln <= 125) {
                wire.push_back(128 | ln);
            } else {
                wire.push_back(128 | 126);
                wire.push_back((ln >> 8) & 255);
                wire.push_back(ln & 255);
            }
            wire.push_back(m0);
            wire.push_back(m1);
            wire.push_back(m2);
            wire.push_back(m3);
            for (int64_t j = 0; j < ln; j++) {
                int64_t pb = (seed + j * 17 + rnd * 3) & 255;
                int64_t mk = m0;
                int64_t rem = j & 3;
                if (rem == 1) mk = m1;
                else if (rem == 2) mk = m2;
                else if (rem == 3) mk = m3;
                wire.push_back(pb ^ mk);
            }
        }

        int wlen = static_cast<int>(wire.size());
        int pos = 0;
        while (pos < wlen) {
            int64_t b0 = wire[pos];
            int64_t b1 = wire[pos + 1];
            pos += 2;
            int64_t fin = (b0 >> 7) & 1;
            int64_t op = b0 & 15;
            int64_t masked = (b1 >> 7) & 1;
            int64_t plen = b1 & 127;
            if (plen == 126) {
                plen = (wire[pos] << 8) | wire[pos + 1];
                pos += 2;
            }
            int64_t m0 = 0, m1 = 0, m2 = 0, m3 = 0;
            if (masked) {
                m0 = wire[pos];
                m1 = wire[pos + 1];
                m2 = wire[pos + 2];
                m3 = wire[pos + 3];
                pos += 4;
            }
            int64_t fh = (fin * 17 + op) % MOD_V;
            for (int j = 0; j < static_cast<int>(plen); j++) {
                int64_t mk = m0;
                int rem = j & 3;
                if (rem == 1) mk = m1;
                else if (rem == 2) mk = m2;
                else if (rem == 3) mk = m3;
                int64_t ch = wire[pos + j] ^ mk;
                fh = (fh * 131 + ch) % MOD_V;
            }
            pos += static_cast<int>(plen);
            total_bytes += plen;
            ck = (ck * 31 + fh) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_bytes), static_cast<long long>(ck));
    return 0;
}
