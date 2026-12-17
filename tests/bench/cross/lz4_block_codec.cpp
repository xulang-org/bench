#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <string_view>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

int lz4_compress(const int64_t* blocks, int src_off, int n, std::array<int, 4096>& ht, int64_t* comp) {
    ht.fill(-1);
    int op = 0;
    int ip = 0;
    int anchor = 0;
    int limit = n - 12;
    int mflimit = n - 5;
    while (ip < limit) {
        int p = src_off + ip;
        uint64_t seq = static_cast<uint64_t>(blocks[p]) |
                       (static_cast<uint64_t>(blocks[p + 1]) << 8) |
                       (static_cast<uint64_t>(blocks[p + 2]) << 16) |
                       (static_cast<uint64_t>(blocks[p + 3]) << 24);
        int h = static_cast<int>(((seq * 73244475ULL) >> 18) & 4095ULL);
        int ref = ht[h];
        ht[h] = ip;
        if (ref >= 0 && (ip - ref) <= 65535) {
            int rp = src_off + ref;
            if (blocks[rp] == blocks[p] && blocks[rp + 1] == blocks[p + 1] &&
                blocks[rp + 2] == blocks[p + 2] && blocks[rp + 3] == blocks[p + 3]) {
                int mlen = 4;
                while (ip + mlen < mflimit && blocks[rp + mlen] == blocks[p + mlen]) {
                    mlen++;
                }
                int lit_len = ip - anchor;
                int m_extra = mlen - 4;
                int tok_lit = (lit_len >= 15) ? 15 : lit_len;
                int tok_m = (m_extra >= 15) ? 15 : m_extra;
                comp[op++] = (tok_lit << 4) | tok_m;
                if (lit_len >= 15) {
                    int rem = lit_len - 15;
                    while (rem >= 255) {
                        comp[op++] = 255;
                        rem -= 255;
                    }
                    comp[op++] = rem;
                }
                for (int j = 0; j < lit_len; j++) {
                    comp[op++] = blocks[src_off + anchor + j];
                }
                int off = ip - ref;
                comp[op++] = off & 255;
                comp[op++] = (off >> 8) & 255;
                if (m_extra >= 15) {
                    int rem = m_extra - 15;
                    while (rem >= 255) {
                        comp[op++] = 255;
                        rem -= 255;
                    }
                    comp[op++] = rem;
                }
                ip += mlen;
                anchor = ip;
                continue;
            }
        }
        ip++;
    }
    int lit_len = n - anchor;
    int tok_lit = (lit_len >= 15) ? 15 : lit_len;
    comp[op++] = tok_lit << 4;
    if (lit_len >= 15) {
        int rem = lit_len - 15;
        while (rem >= 255) {
            comp[op++] = 255;
            rem -= 255;
        }
        comp[op++] = rem;
    }
    for (int j = 0; j < lit_len; j++) {
        comp[op++] = blocks[src_off + anchor + j];
    }
    return op;
}

void lz4_decompress(const int64_t* comp, int clen, int64_t* decomp) {
    int ip = 0;
    int op = 0;
    while (ip < clen) {
        int tok = static_cast<int>(comp[ip++]);
        int lit_len = tok >> 4;
        if (lit_len == 15) {
            while (true) {
                int b = static_cast<int>(comp[ip++]);
                lit_len += b;
                if (b != 255) break;
            }
        }
        for (int j = 0; j < lit_len; j++) {
            decomp[op++] = comp[ip++];
        }
        if (ip >= clen) break;
        int off = static_cast<int>(comp[ip] | (comp[ip + 1] << 8));
        ip += 2;
        int mlen = (tok & 15) + 4;
        if ((tok & 15) == 15) {
            while (true) {
                int b = static_cast<int>(comp[ip++]);
                mlen += b;
                if (b != 255) break;
            }
        }
        int mp = op - off;
        for (int j = 0; j < mlen; j++) {
            decomp[op++] = decomp[mp + j];
        }
    }
}

}  // namespace

int main() {
    constexpr int blk_len = 32768;
    uint64_t rng = 135724680ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    constexpr std::array<std::string_view, 6> phrases = {
        "{\"level\":\"INFO\",\"service\":\"storage-node\",\"msg\":\"compaction_ok\",\"ms\":",
        "{\"level\":\"WARN\",\"service\":\"rpc-gateway\",\"msg\":\"retry_backoff\",\"ms\":",
        "SELECT region, category, SUM(amount) FROM orders WHERE status = 1; ",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",
        "GET /api/v1/users/profile HTTP/1.1\r\nHost: api.xulang.org\r\n\r\n",
        "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    };

    std::vector<int64_t> blocks(24 * blk_len);
    std::vector<int64_t> src(blk_len + 256);

    for (int bi = 0; bi < 24; bi++) {
        int slen = 0;
        while (slen < blk_len) {
            int k = static_cast<int>(next_rng() % 10LL);
            if (k < 6) {
                for (unsigned char c : phrases[k]) {
                    src[slen++] = static_cast<int64_t>(c);
                }
                int64_t v = next_rng() % 1000LL;
                src[slen++] = 48 + (v / 100LL);
                src[slen++] = 48 + ((v / 10LL) % 10LL);
                src[slen++] = 48 + (v % 10LL);
                src[slen++] = 10;
            } else if (k < 8) {
                int64_t ch = 65LL + (next_rng() % 26LL);
                int rl = static_cast<int>(12LL + (next_rng() % 48LL));
                for (int j = 0; j < rl; j++) src[slen++] = ch;
            } else {
                int rl = static_cast<int>(8LL + (next_rng() % 24LL));
                for (int j = 0; j < rl; j++) {
                    src[slen++] = 32LL + (next_rng() % 95LL);
                }
            }
        }
        std::copy_n(src.data(), blk_len, blocks.data() + bi * blk_len);
    }

    std::array<int, 4096> ht{};
    std::vector<int64_t> comp(blk_len + 4096);
    std::vector<int64_t> decomp(blk_len);

    int64_t total_comp = 0;
    int64_t ck = 0;
    for (int rnd = 0; rnd < 4; rnd++) {
        for (int bi = 0; bi < 24; bi++) {
            int clen = lz4_compress(blocks.data(), bi * blk_len, blk_len, ht, comp.data());
            lz4_decompress(comp.data(), clen, decomp.data());
            int64_t h = clen;
            for (int i = 0; i < blk_len; i++) {
                h = (h * 131LL + decomp[i]) % MOD_V;
            }
            total_comp += clen;
            ck = (ck * 31LL + h) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_comp), static_cast<long long>(ck));
    return 0;
}
