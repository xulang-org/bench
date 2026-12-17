#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

uint64_t crc32_slice(const std::array<uint64_t, 256>& crc_tbl, const int64_t* buf, int start, int length) {
    constexpr uint64_t mask32 = 4294967295ULL;
    uint64_t c = mask32;
    int end = start + length;
    for (int i = start; i < end; i++) {
        int idx = static_cast<int>((c ^ static_cast<uint64_t>(buf[i])) & 255ULL);
        c = crc_tbl[idx] ^ (c >> 8);
    }
    return c ^ mask32;
}

void kv_put(std::vector<int64_t>& kv_key, std::vector<int64_t>& kv_val, int64_t k, int64_t v) {
    constexpr uint64_t kv_mask = 8191ULL;
    int slot = static_cast<int>(((static_cast<uint64_t>(k) * 2654435761ULL) >> 16) & kv_mask);
    int first_tomb = -1;
    while (true) {
        int64_t cur = kv_key[slot];
        if (cur == k) {
            kv_val[slot] = v;
            return;
        }
        if (cur == -1) {
            int dst = (first_tomb != -1) ? first_tomb : slot;
            kv_key[dst] = k;
            kv_val[dst] = v;
            return;
        }
        if (cur == -2 && first_tomb == -1) {
            first_tomb = slot;
        }
        slot = (slot + 1) & static_cast<int>(kv_mask);
    }
}

void kv_del(std::vector<int64_t>& kv_key, std::vector<int64_t>& kv_val, int64_t k) {
    constexpr uint64_t kv_mask = 8191ULL;
    int slot = static_cast<int>(((static_cast<uint64_t>(k) * 2654435761ULL) >> 16) & kv_mask);
    while (true) {
        int64_t cur = kv_key[slot];
        if (cur == -1) return;
        if (cur == k) {
            kv_key[slot] = -2;
            kv_val[slot] = 0;
            return;
        }
        slot = (slot + 1) & static_cast<int>(kv_mask);
    }
}

int64_t kv_get(const std::vector<int64_t>& kv_key, const std::vector<int64_t>& kv_val, int64_t k) {
    constexpr uint64_t kv_mask = 8191ULL;
    int slot = static_cast<int>(((static_cast<uint64_t>(k) * 2654435761ULL) >> 16) & kv_mask);
    while (true) {
        int64_t cur = kv_key[slot];
        if (cur == -1) return -1;
        if (cur == k) return kv_val[slot];
        slot = (slot + 1) & static_cast<int>(kv_mask);
    }
}

}  // namespace

int main() {
    constexpr uint64_t poly = 3988292384ULL;
    std::array<uint64_t, 256> crc_tbl{};
    for (int i = 0; i < 256; i++) {
        uint64_t c = static_cast<uint64_t>(i);
        for (int b = 0; b < 8; b++) {
            if ((c & 1ULL) != 0) c = poly ^ (c >> 1);
            else c >>= 1;
        }
        crc_tbl[i] = c;
    }

    constexpr int kv_cap = 8192;
    std::vector<int64_t> kv_key(kv_cap, -1);
    std::vector<int64_t> kv_val(kv_cap, 0);
    std::vector<int64_t> buf(180000);

    uint64_t rng = 999888777ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    int64_t lsn = 1;
    int64_t replayed = 0;
    int64_t ck = 0;

    for (int seg = 0; seg < 40; seg++) {
        int blen = 0;
        for (int rec = 0; rec < 3000; rec++) {
            int64_t op = ((next_rng() % 6LL) == 0) ? 2 : 1;
            int64_t key = next_rng() % 4096LL;
            int64_t vlen = 0;
            if (op == 1) {
                vlen = 8LL + (next_rng() % 32LL);
            }
            int64_t seed = (next_rng() >> 4) & 255LL;

            int rec_start = blen;
            buf[blen] = 87;
            buf[blen + 1] = 76;
            buf[blen + 2] = op;
            buf[blen + 3] = (lsn ^ key) & 255LL;
            buf[blen + 4] = lsn & 255LL;
            buf[blen + 5] = (lsn >> 8) & 255LL;
            buf[blen + 6] = (lsn >> 16) & 255LL;
            buf[blen + 7] = (lsn >> 24) & 255LL;
            buf[blen + 8] = key & 255LL;
            buf[blen + 9] = (key >> 8) & 255LL;
            buf[blen + 10] = (key >> 16) & 255LL;
            buf[blen + 11] = (key >> 24) & 255LL;
            buf[blen + 12] = vlen & 255LL;
            buf[blen + 13] = (vlen >> 8) & 255LL;
            blen += 14;
            int vl = static_cast<int>(vlen);
            for (int j = 0; j < vl; j++) {
                buf[blen++] = (seed + static_cast<int64_t>(j) * 13LL + lsn) & 255LL;
            }
            uint64_t crc = crc32_slice(crc_tbl, buf.data(), rec_start, 14 + vl);
            buf[blen] = static_cast<int64_t>(crc & 255ULL);
            buf[blen + 1] = static_cast<int64_t>((crc >> 8) & 255ULL);
            buf[blen + 2] = static_cast<int64_t>((crc >> 16) & 255ULL);
            buf[blen + 3] = static_cast<int64_t>((crc >> 24) & 255ULL);
            blen += 4;
            lsn++;
        }

        if ((seg % 4) == 3) {
            blen -= 7;
        } else if ((seg % 5) == 4) {
            buf[blen - 2] ^= 1LL;
        }

        int pos = 0;
        int64_t seg_rep = 0;
        int64_t early = 0;
        while (pos < blen) {
            if (pos + 18 > blen) {
                early = 1;
                break;
            }
            if (buf[pos] != 87 || buf[pos + 1] != 76) {
                early = 1;
                break;
            }
            int64_t op = buf[pos + 2];
            if (op != 1 && op != 2) {
                early = 1;
                break;
            }
            int vlen = static_cast<int>(buf[pos + 12] | (buf[pos + 13] << 8));
            if (pos + 18 + vlen > blen) {
                early = 1;
                break;
            }
            uint64_t stored = static_cast<uint64_t>(buf[pos + 14 + vlen]) |
                              (static_cast<uint64_t>(buf[pos + 15 + vlen]) << 8) |
                              (static_cast<uint64_t>(buf[pos + 16 + vlen]) << 16) |
                              (static_cast<uint64_t>(buf[pos + 17 + vlen]) << 24);
            uint64_t calc = crc32_slice(crc_tbl, buf.data(), pos, 14 + vlen);
            if (calc != stored) {
                early = 1;
                break;
            }
            int64_t key = buf[pos + 8] | (buf[pos + 9] << 8) | (buf[pos + 10] << 16) | (buf[pos + 11] << 24);
            if (op == 1) {
                int64_t vh = 0;
                for (int j = 0; j < vlen; j++) {
                    vh = (vh * 131LL + buf[pos + 14 + j]) % MOD_V;
                }
                kv_put(kv_key, kv_val, key, vh);
            } else {
                kv_del(kv_key, kv_val, key);
            }
            seg_rep++;
            pos += 18 + vlen;
        }
        replayed += seg_rep;
        ck = (ck * 37LL + static_cast<int64_t>(seg) * 1009LL + seg_rep * 17LL + early) % MOD_V;
    }

    for (int64_t k = 0; k < 4096; k++) {
        int64_t v = kv_get(kv_key, kv_val, k);
        if (v >= 0) {
            ck = (ck * 31LL + k * 97LL + v) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(replayed), static_cast<long long>(ck));
    return 0;
}
