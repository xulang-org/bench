#include <array>
#include <bit>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int64_t NCHUNKS = 64;
constexpr int64_t WORDS = 64;
constexpr int64_t ARRAY_MAX = 64;
constexpr int64_t NMAPS = 48;

inline int64_t popc64(uint64_t x) {
    return static_cast<int64_t>(std::popcount(x));
}

int64_t bits_to_array(const std::vector<uint64_t>& bpool, size_t boff,
                      std::vector<int64_t>& arr, size_t aoff) {
    int64_t cnt = 0;
    for (int64_t w = 0; w < WORDS; ++w) {
        uint64_t word = bpool[boff + static_cast<size_t>(w)];
        while (word != 0) {
            int64_t tz = static_cast<int64_t>(std::countr_zero(word));
            arr[aoff + static_cast<size_t>(cnt)] = w * 64 + tz;
            ++cnt;
            word &= word - 1;
        }
    }
    return cnt;
}

void c_copy(std::vector<int64_t>& kind, std::vector<int64_t>& alen,
            std::vector<int64_t>& arr, std::vector<uint64_t>& bpool,
            size_t src, size_t dst) {
    int64_t k = kind[src];
    kind[dst] = k;
    alen[dst] = alen[src];
    size_t so = src * 64;
    size_t doff = dst * 64;
    if (k == 1) {
        int64_t n = alen[src];
        for (int64_t i = 0; i < n; ++i) {
            auto ui = static_cast<size_t>(i);
            arr[doff + ui] = arr[so + ui];
        }
    } else if (k == 2) {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) {
            bpool[doff + w] = bpool[so + w];
        }
    }
}

void c_and(std::vector<int64_t>& kind, std::vector<int64_t>& alen,
           std::vector<int64_t>& arr, std::vector<uint64_t>& bpool,
           size_t ia, size_t ib, size_t dst) {
    int64_t ka = kind[ia];
    int64_t kb = kind[ib];
    if (ka == 0 || kb == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
        return;
    }
    size_t ao_a = ia * 64;
    size_t ao_b = ib * 64;
    size_t ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia];
        int64_t lb = alen[ib];
        int64_t i = 0;
        int64_t j = 0;
        int64_t n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + static_cast<size_t>(i)];
            int64_t vb = arr[ao_b + static_cast<size_t>(j)];
            if (va < vb) ++i;
            else if (va > vb) ++j;
            else {
                arr[ao_d + static_cast<size_t>(n++)] = va;
                ++i;
                ++j;
            }
        }
        kind[dst] = (n == 0) ? 0 : 1;
        alen[dst] = n;
        return;
    }
    if (ka == 1 && kb == 2) {
        int64_t la = alen[ia];
        int64_t n = 0;
        for (int64_t i = 0; i < la; ++i) {
            int64_t v = arr[ao_a + static_cast<size_t>(i)];
            if ((bpool[ao_b + static_cast<size_t>(v >> 6)] >> (v & 63)) & 1ULL) {
                arr[ao_d + static_cast<size_t>(n++)] = v;
            }
        }
        kind[dst] = (n == 0) ? 0 : 1;
        alen[dst] = n;
        return;
    }
    if (ka == 2 && kb == 1) {
        int64_t lb = alen[ib];
        int64_t n = 0;
        for (int64_t j = 0; j < lb; ++j) {
            int64_t v = arr[ao_b + static_cast<size_t>(j)];
            if ((bpool[ao_a + static_cast<size_t>(v >> 6)] >> (v & 63)) & 1ULL) {
                arr[ao_d + static_cast<size_t>(n++)] = v;
            }
        }
        kind[dst] = (n == 0) ? 0 : 1;
        alen[dst] = n;
        return;
    }
    int64_t card = 0;
    for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) {
        uint64_t val = bpool[ao_a + w] & bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += popc64(val);
    }
    if (card == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
    } else if (card <= ARRAY_MAX) {
        kind[dst] = 1;
        alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d);
    } else {
        kind[dst] = 2;
        alen[dst] = card;
    }
}

void c_or(std::vector<int64_t>& kind, std::vector<int64_t>& alen,
          std::vector<int64_t>& arr, std::vector<uint64_t>& bpool,
          size_t ia, size_t ib, size_t dst, std::array<int64_t, 128>& tmp) {
    int64_t ka = kind[ia];
    int64_t kb = kind[ib];
    if (ka == 0) { c_copy(kind, alen, arr, bpool, ib, dst); return; }
    if (kb == 0) { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    size_t ao_a = ia * 64;
    size_t ao_b = ib * 64;
    size_t ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia];
        int64_t lb = alen[ib];
        int64_t i = 0;
        int64_t j = 0;
        size_t n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + static_cast<size_t>(i)];
            int64_t vb = arr[ao_b + static_cast<size_t>(j)];
            if (va < vb) { tmp[n++] = va; ++i; }
            else if (va > vb) { tmp[n++] = vb; ++j; }
            else { tmp[n++] = va; ++i; ++j; }
        }
        while (i < la) { tmp[n++] = arr[ao_a + static_cast<size_t>(i++)]; }
        while (j < lb) { tmp[n++] = arr[ao_b + static_cast<size_t>(j++)]; }
        if (static_cast<int64_t>(n) <= ARRAY_MAX) {
            kind[dst] = 1;
            alen[dst] = static_cast<int64_t>(n);
            for (size_t t = 0; t < n; ++t) arr[ao_d + t] = tmp[t];
        } else {
            kind[dst] = 2;
            alen[dst] = static_cast<int64_t>(n);
            for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) bpool[ao_d + w] = 0;
            for (size_t t = 0; t < n; ++t) {
                int64_t v = tmp[t];
                bpool[ao_d + static_cast<size_t>(v >> 6)] |= 1ULL << (v & 63);
            }
        }
        return;
    }
    if (ka == 1 && kb == 2) {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) bpool[ao_d + w] = bpool[ao_b + w];
        int64_t la = alen[ia];
        for (int64_t i = 0; i < la; ++i) {
            int64_t v = arr[ao_a + static_cast<size_t>(i)];
            bpool[ao_d + static_cast<size_t>(v >> 6)] |= 1ULL << (v & 63);
        }
        int64_t card = 0;
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) card += popc64(bpool[ao_d + w]);
        kind[dst] = 2;
        alen[dst] = card;
        return;
    }
    if (ka == 2 && kb == 1) {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) bpool[ao_d + w] = bpool[ao_a + w];
        int64_t lb = alen[ib];
        for (int64_t j = 0; j < lb; ++j) {
            int64_t v = arr[ao_b + static_cast<size_t>(j)];
            bpool[ao_d + static_cast<size_t>(v >> 6)] |= 1ULL << (v & 63);
        }
        int64_t card = 0;
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) card += popc64(bpool[ao_d + w]);
        kind[dst] = 2;
        alen[dst] = card;
        return;
    }
    int64_t card = 0;
    for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) {
        uint64_t val = bpool[ao_a + w] | bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += popc64(val);
    }
    kind[dst] = 2;
    alen[dst] = card;
}

void c_andnot(std::vector<int64_t>& kind, std::vector<int64_t>& alen,
              std::vector<int64_t>& arr, std::vector<uint64_t>& bpool,
              size_t ia, size_t ib, size_t dst) {
    int64_t ka = kind[ia];
    int64_t kb = kind[ib];
    if (ka == 0) { kind[dst] = 0; alen[dst] = 0; return; }
    if (kb == 0) { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    size_t ao_a = ia * 64;
    size_t ao_b = ib * 64;
    size_t ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia];
        int64_t lb = alen[ib];
        int64_t i = 0;
        int64_t j = 0;
        int64_t n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + static_cast<size_t>(i)];
            int64_t vb = arr[ao_b + static_cast<size_t>(j)];
            if (va < vb) { arr[ao_d + static_cast<size_t>(n++)] = va; ++i; }
            else if (va > vb) { ++j; }
            else { ++i; ++j; }
        }
        while (i < la) { arr[ao_d + static_cast<size_t>(n++)] = arr[ao_a + static_cast<size_t>(i++)]; }
        kind[dst] = (n == 0) ? 0 : 1;
        alen[dst] = n;
        return;
    }
    if (ka == 1 && kb == 2) {
        int64_t la = alen[ia];
        int64_t n = 0;
        for (int64_t i = 0; i < la; ++i) {
            int64_t v = arr[ao_a + static_cast<size_t>(i)];
            if (((bpool[ao_b + static_cast<size_t>(v >> 6)] >> (v & 63)) & 1ULL) == 0) {
                arr[ao_d + static_cast<size_t>(n++)] = v;
            }
        }
        kind[dst] = (n == 0) ? 0 : 1;
        alen[dst] = n;
        return;
    }
    int64_t card = 0;
    if (ka == 2 && kb == 1) {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) bpool[ao_d + w] = bpool[ao_a + w];
        int64_t lb = alen[ib];
        for (int64_t j = 0; j < lb; ++j) {
            int64_t v = arr[ao_b + static_cast<size_t>(j)];
            bpool[ao_d + static_cast<size_t>(v >> 6)] &= ~(1ULL << (v & 63));
        }
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) card += popc64(bpool[ao_d + w]);
    } else {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) {
            uint64_t val = bpool[ao_a + w] & ~bpool[ao_b + w];
            bpool[ao_d + w] = val;
            card += popc64(val);
        }
    }
    if (card == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
    } else if (card <= ARRAY_MAX) {
        kind[dst] = 1;
        alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d);
    } else {
        kind[dst] = 2;
        alen[dst] = card;
    }
}

void c_xor(std::vector<int64_t>& kind, std::vector<int64_t>& alen,
           std::vector<int64_t>& arr, std::vector<uint64_t>& bpool,
           size_t ia, size_t ib, size_t dst, std::array<int64_t, 128>& tmp) {
    int64_t ka = kind[ia];
    int64_t kb = kind[ib];
    if (ka == 0) { c_copy(kind, alen, arr, bpool, ib, dst); return; }
    if (kb == 0) { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    size_t ao_a = ia * 64;
    size_t ao_b = ib * 64;
    size_t ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia];
        int64_t lb = alen[ib];
        int64_t i = 0;
        int64_t j = 0;
        size_t n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + static_cast<size_t>(i)];
            int64_t vb = arr[ao_b + static_cast<size_t>(j)];
            if (va < vb) { tmp[n++] = va; ++i; }
            else if (va > vb) { tmp[n++] = vb; ++j; }
            else { ++i; ++j; }
        }
        while (i < la) { tmp[n++] = arr[ao_a + static_cast<size_t>(i++)]; }
        while (j < lb) { tmp[n++] = arr[ao_b + static_cast<size_t>(j++)]; }
        if (n == 0) {
            kind[dst] = 0;
            alen[dst] = 0;
        } else if (static_cast<int64_t>(n) <= ARRAY_MAX) {
            kind[dst] = 1;
            alen[dst] = static_cast<int64_t>(n);
            for (size_t t = 0; t < n; ++t) arr[ao_d + t] = tmp[t];
        } else {
            kind[dst] = 2;
            alen[dst] = static_cast<int64_t>(n);
            for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) bpool[ao_d + w] = 0;
            for (size_t t = 0; t < n; ++t) {
                int64_t v = tmp[t];
                bpool[ao_d + static_cast<size_t>(v >> 6)] |= 1ULL << (v & 63);
            }
        }
        return;
    }
    if (ka == 1 && kb == 2) {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) bpool[ao_d + w] = bpool[ao_b + w];
        int64_t la = alen[ia];
        for (int64_t i = 0; i < la; ++i) {
            int64_t v = arr[ao_a + static_cast<size_t>(i)];
            bpool[ao_d + static_cast<size_t>(v >> 6)] ^= 1ULL << (v & 63);
        }
    } else if (ka == 2 && kb == 1) {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) bpool[ao_d + w] = bpool[ao_a + w];
        int64_t lb = alen[ib];
        for (int64_t j = 0; j < lb; ++j) {
            int64_t v = arr[ao_b + static_cast<size_t>(j)];
            bpool[ao_d + static_cast<size_t>(v >> 6)] ^= 1ULL << (v & 63);
        }
    } else {
        for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) {
            bpool[ao_d + w] = bpool[ao_a + w] ^ bpool[ao_b + w];
        }
    }
    int64_t card = 0;
    for (size_t w = 0; w < static_cast<size_t>(WORDS); ++w) card += popc64(bpool[ao_d + w]);
    if (card == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
    } else if (card <= ARRAY_MAX) {
        kind[dst] = 1;
        alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d);
    } else {
        kind[dst] = 2;
        alen[dst] = card;
    }
}

int64_t c_rank(const std::vector<int64_t>& kind, const std::vector<int64_t>& alen,
               const std::vector<int64_t>& arr, const std::vector<uint64_t>& bpool,
               size_t idx, int64_t limit) {
    int64_t k = kind[idx];
    if (k == 0) return 0;
    size_t off = idx * 64;
    if (k == 1) {
        int64_t lo = 0;
        int64_t hi = alen[idx];
        while (lo < hi) {
            int64_t mid = (lo + hi) >> 1;
            if (arr[off + static_cast<size_t>(mid)] <= limit) lo = mid + 1;
            else hi = mid;
        }
        return lo;
    }
    int64_t full_w = limit >> 6;
    int64_t rem = limit & 63;
    int64_t r = 0;
    for (int64_t w = 0; w < full_w; ++w) {
        r += popc64(bpool[off + static_cast<size_t>(w)]);
    }
    uint64_t mask = (rem == 63) ? ~0ULL : ((1ULL << (rem + 1)) - 1ULL);
    r += popc64(bpool[off + static_cast<size_t>(full_w)] & mask);
    return r;
}

}  // namespace

int main() {
    constexpr size_t n_slots = static_cast<size_t>(NMAPS * NCHUNKS + 2);
    constexpr size_t res1 = static_cast<size_t>(NMAPS * NCHUNKS);
    constexpr size_t res2 = res1 + 1;

    std::vector<int64_t> kind(n_slots, 0);
    std::vector<int64_t> alen(n_slots, 0);
    std::vector<int64_t> arr(n_slots * 64, 0);
    std::vector<uint64_t> bpool(n_slots * 64, 0);
    std::array<int64_t, 128> tmp{};

    int64_t rng = 76543219;
    for (int64_t bi = 0; bi < NMAPS; ++bi) {
        for (int64_t c = 0; c < NCHUNKS; ++c) {
            auto slot = static_cast<size_t>(bi * NCHUNKS + c);
            size_t soff = slot * 64;
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t mode = (bi + c + (rng >> 12)) % 5;
            if (mode == 0) {
                kind[slot] = 0;
                alen[slot] = 0;
            } else if (mode == 1 || mode == 2) {
                int64_t cnt = 12 + ((rng >> 4) % 45);
                for (int64_t k = 0; k < cnt; ++k) {
                    rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                    int64_t v = (rng >> 8) & 4095;
                    bpool[soff + static_cast<size_t>(v >> 6)] |= 1ULL << (v & 63);
                }
                kind[slot] = 1;
                alen[slot] = bits_to_array(bpool, soff, arr, soff);
            } else {
                int64_t cnt = 180 + ((rng >> 4) % 1020);
                int64_t card = 0;
                for (int64_t k = 0; k < cnt; ++k) {
                    rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                    int64_t v = (rng >> 8) & 4095;
                    size_t w = static_cast<size_t>(v >> 6);
                    uint64_t m = 1ULL << (v & 63);
                    if ((bpool[soff + w] & m) == 0) {
                        bpool[soff + w] |= m;
                        ++card;
                    }
                }
                if (card <= ARRAY_MAX) {
                    kind[slot] = 1;
                    alen[slot] = bits_to_array(bpool, soff, arr, soff);
                } else {
                    kind[slot] = 2;
                    alen[slot] = card;
                }
            }
        }
    }

    int64_t total_card = 0;
    int64_t ck = 0;
    for (int64_t q = 0; q < 600; ++q) {
        int64_t a = (q * 7 + 3) % NMAPS;
        int64_t b = (q * 13 + 11) % NMAPS;
        int64_t c_idx = (q * 19 + 5) % NMAPS;
        int64_t op = q & 3;
        int64_t limit_val = (q * 4093 + 127) & 4095;
        int64_t q_card = 0;
        int64_t q_rank = 0;
        int64_t q_kinds = 0;
        for (int64_t ch = 0; ch < NCHUNKS; ++ch) {
            auto sa = static_cast<size_t>(a * NCHUNKS + ch);
            auto sb = static_cast<size_t>(b * NCHUNKS + ch);
            if (op == 0) c_and(kind, alen, arr, bpool, sa, sb, res1);
            else if (op == 1) c_or(kind, alen, arr, bpool, sa, sb, res1, tmp);
            else if (op == 2) c_andnot(kind, alen, arr, bpool, sa, sb, res1);
            else c_xor(kind, alen, arr, bpool, sa, sb, res1, tmp);
            size_t out_slot = res1;
            if ((q & 1) == 0) {
                auto sc = static_cast<size_t>(c_idx * NCHUNKS + ch);
                c_and(kind, alen, arr, bpool, res1, sc, res2);
                out_slot = res2;
            }
            q_card += alen[out_slot];
            q_rank += c_rank(kind, alen, arr, bpool, out_slot, limit_val);
            q_kinds = (q_kinds * 3 + kind[out_slot]) % 997;
        }
        total_card += q_card;
        ck = (ck * 31 + q_card * 17 + q_rank * 7 + q_kinds) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_card),
                static_cast<long long>(ck));
    return 0;
}
