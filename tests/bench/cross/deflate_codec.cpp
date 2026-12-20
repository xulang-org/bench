#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

int64_t rev_bits(int64_t val, int nbits) {
    uint64_t v = static_cast<uint64_t>(val);
    uint64_t r = 0;
    for (int i = 0; i < nbits; ++i) {
        r = (r << 1) | (v & 1ULL);
        v >>= 1;
    }
    return static_cast<int64_t>(r);
}

void put_bits(std::vector<int64_t>& out, int64_t& out_len, uint64_t& bit_buf, int64_t& bit_cnt,
              int64_t code, int64_t nbits) {
    uint64_t bb = bit_buf | (static_cast<uint64_t>(code) << bit_cnt);
    int64_t bc = bit_cnt + nbits;
    while (bc >= 8) {
        out[static_cast<size_t>(out_len++)] = static_cast<int64_t>(bb & 255ULL);
        bb >>= 8;
        bc -= 8;
    }
    bit_buf = bb;
    bit_cnt = bc;
}

int64_t get_bits(const std::vector<int64_t>& inp, int64_t inp_len, int64_t& byte_pos,
                 uint64_t& bit_buf, int64_t& bit_cnt, int64_t nbits) {
    while (bit_cnt < nbits) {
        uint64_t b = (byte_pos < inp_len)
                         ? static_cast<uint64_t>(inp[static_cast<size_t>(byte_pos++)])
                         : 0ULL;
        bit_buf |= b << bit_cnt;
        bit_cnt += 8;
    }
    uint64_t mask = (1ULL << nbits) - 1ULL;
    int64_t res = static_cast<int64_t>(bit_buf & mask);
    bit_buf >>= nbits;
    bit_cnt -= nbits;
    return res;
}

}  // namespace

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    constexpr int blk_size = 16384;
    constexpr int n_blocks = 16;
    constexpr int ht_size = 4096;
    constexpr int max_chain = 16;

    std::array<int64_t, 288> sym_code{};
    std::array<int64_t, 288> sym_len{};
    for (int64_t s = 0; s <= 287; ++s) {
        if (s <= 143) {
            sym_code[static_cast<size_t>(s)] = rev_bits(48 + s, 8);
            sym_len[static_cast<size_t>(s)] = 8;
        } else if (s <= 255) {
            sym_code[static_cast<size_t>(s)] = rev_bits(400 + (s - 144), 9);
            sym_len[static_cast<size_t>(s)] = 9;
        } else if (s <= 279) {
            sym_code[static_cast<size_t>(s)] = rev_bits(s - 256, 7);
            sym_len[static_cast<size_t>(s)] = 7;
        } else {
            sym_code[static_cast<size_t>(s)] = rev_bits(192 + (s - 280), 8);
            sym_len[static_cast<size_t>(s)] = 8;
        }
    }

    constexpr std::array<int64_t, 29> len_base = {
        3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
        35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258
    };
    constexpr std::array<int64_t, 29> len_extra = {
        0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2,
        3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0
    };
    constexpr std::array<int64_t, 30> dist_base = {
        1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193,
        257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577
    };
    constexpr std::array<int64_t, 30> dist_extra = {
        0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6,
        7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13
    };

    std::array<int64_t, 512> dec_lut{};
    dec_lut.fill(-1);
    for (int64_t s = 0; s <= 287; ++s) {
        int64_t nb = sym_len[static_cast<size_t>(s)];
        int64_t rc = sym_code[static_cast<size_t>(s)];
        int64_t step = 1LL << nb;
        for (int64_t v = rc; v < 512; v += step) {
            dec_lut[static_cast<size_t>(v)] = (s << 4) | nb;
        }
    }

    std::vector<int64_t> src(static_cast<size_t>(blk_size));
    std::vector<int64_t> dec(static_cast<size_t>(blk_size));
    std::vector<int64_t> enc(static_cast<size_t>(blk_size * 2));
    std::vector<int> head(static_cast<size_t>(ht_size));
    std::vector<int> prev(static_cast<size_t>(blk_size));

    uint64_t rng = 11223344ULL;
    int64_t total_bits = 0;
    int64_t ck = 0;

    for (int pass = 0; pass < 4; ++pass) {
        for (int bi = 0; bi < n_blocks; ++bi) {
            for (int i = 0; i < blk_size; ++i) {
                if ((i & 63) < 40) {
                    int64_t v = 97 + ((i + bi * 3 + pass) % 24);
                    if ((i & 7) == 0) v = 32;
                    if ((i & 15) == 15) v = 58;
                    src[static_cast<size_t>(i)] = v;
                } else {
                    rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                    src[static_cast<size_t>(i)] = static_cast<int64_t>((rng >> 8) & 127ULL);
                }
            }

            std::fill(head.begin(), head.end(), -1);
            int64_t enc_len = 0;
            uint64_t bit_buf = 0;
            int64_t bit_cnt = 0;
            int pos = 0;

            while (pos < blk_size) {
                int best_len = 0;
                int best_dist = 0;
                if (pos + 3 <= blk_size) {
                    int h = static_cast<int>(
                        ((src[static_cast<size_t>(pos)] * 31 + src[static_cast<size_t>(pos + 1)]) * 31 +
                         src[static_cast<size_t>(pos + 2)]) & 4095);
                    int cand = head[static_cast<size_t>(h)];
                    prev[static_cast<size_t>(pos)] = cand;
                    head[static_cast<size_t>(h)] = pos;
                    int steps = 0;
                    while (cand >= 0 && steps < max_chain) {
                        int dist = pos - cand;
                        if (dist > 0 && dist <= 32768) {
                            int ml = 0;
                            int max_l = blk_size - pos;
                            if (max_l > 258) max_l = 258;
                            while (ml < max_l &&
                                   src[static_cast<size_t>(cand + ml)] == src[static_cast<size_t>(pos + ml)]) {
                                ++ml;
                            }
                            if (ml >= 3 && ml > best_len) {
                                best_len = ml;
                                best_dist = dist;
                                if (best_len == 258) break;
                            }
                        }
                        cand = prev[static_cast<size_t>(cand)];
                        ++steps;
                    }
                }
                if (best_len >= 3) {
                    int li = 0;
                    while (li < 28 && len_base[static_cast<size_t>(li + 1)] <= best_len) ++li;
                    size_t lsym = static_cast<size_t>(257 + li);
                    put_bits(enc, enc_len, bit_buf, bit_cnt, sym_code[lsym], sym_len[lsym]);
                    if (len_extra[static_cast<size_t>(li)] > 0) {
                        put_bits(enc, enc_len, bit_buf, bit_cnt,
                                 best_len - len_base[static_cast<size_t>(li)],
                                 len_extra[static_cast<size_t>(li)]);
                    }
                    int di = 0;
                    while (di < 29 && dist_base[static_cast<size_t>(di + 1)] <= best_dist) ++di;
                    put_bits(enc, enc_len, bit_buf, bit_cnt, rev_bits(di, 5), 5);
                    if (dist_extra[static_cast<size_t>(di)] > 0) {
                        put_bits(enc, enc_len, bit_buf, bit_cnt,
                                 best_dist - dist_base[static_cast<size_t>(di)],
                                 dist_extra[static_cast<size_t>(di)]);
                    }
                    int end_pos = pos + best_len;
                    for (int p2 = pos + 1; p2 < end_pos && p2 + 3 <= blk_size; ++p2) {
                        int h2 = static_cast<int>(
                            ((src[static_cast<size_t>(p2)] * 31 + src[static_cast<size_t>(p2 + 1)]) * 31 +
                             src[static_cast<size_t>(p2 + 2)]) & 4095);
                        prev[static_cast<size_t>(p2)] = head[static_cast<size_t>(h2)];
                        head[static_cast<size_t>(h2)] = p2;
                    }
                    pos = end_pos;
                } else {
                    size_t lit = static_cast<size_t>(src[static_cast<size_t>(pos++)]);
                    put_bits(enc, enc_len, bit_buf, bit_cnt, sym_code[lit], sym_len[lit]);
                }
            }
            put_bits(enc, enc_len, bit_buf, bit_cnt, sym_code[256], sym_len[256]);
            total_bits += enc_len * 8 + bit_cnt;
            if (bit_cnt > 0) enc[static_cast<size_t>(enc_len++)] = static_cast<int64_t>(bit_buf & 255ULL);

            int64_t byte_pos = 0;
            int64_t elen = enc_len;
            bit_buf = 0;
            bit_cnt = 0;
            int dpos = 0;
            for (;;) {
                while (bit_cnt < 9 && byte_pos < elen) {
                    bit_buf |= static_cast<uint64_t>(enc[static_cast<size_t>(byte_pos++)]) << bit_cnt;
                    bit_cnt += 8;
                }
                int64_t entry = dec_lut[static_cast<size_t>(bit_buf & 511ULL)];
                int64_t sym = entry >> 4;
                int64_t nb = entry & 15;
                bit_buf >>= nb;
                bit_cnt -= nb;
                if (sym < 256) {
                    dec[static_cast<size_t>(dpos++)] = sym;
                } else if (sym == 256) {
                    break;
                } else {
                    size_t li = static_cast<size_t>(sym - 257);
                    int64_t mlen = len_base[li];
                    if (len_extra[li] > 0) {
                        mlen += get_bits(enc, elen, byte_pos, bit_buf, bit_cnt, len_extra[li]);
                    }
                    size_t di = static_cast<size_t>(
                        rev_bits(get_bits(enc, elen, byte_pos, bit_buf, bit_cnt, 5), 5));
                    int64_t mdist = dist_base[di];
                    if (dist_extra[di] > 0) {
                        mdist += get_bits(enc, elen, byte_pos, bit_buf, bit_cnt, dist_extra[di]);
                    }
                    for (int64_t k = 0; k < mlen; ++k) {
                        dec[static_cast<size_t>(dpos)] = dec[static_cast<size_t>(dpos - mdist)];
                        ++dpos;
                    }
                }
            }
            if (dpos != blk_size) return 1;
            int64_t h_blk = elen;
            for (int i = 0; i < blk_size; ++i) {
                if (dec[static_cast<size_t>(i)] != src[static_cast<size_t>(i)]) return 1;
                if ((i & 7) == 0) h_blk = (h_blk * 131 + dec[static_cast<size_t>(i)]) % mod_v;
            }
            ck = (ck * 31 + h_blk) % mod_v;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_bits), static_cast<long long>(ck));
    return 0;
}
