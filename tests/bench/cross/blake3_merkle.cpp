#include <array>
#include <bit>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr std::array<uint32_t, 8> B3_IV = {
    0x6A09E667u, 0xBB67AE85u, 0x3C6EF372u, 0xA54FF53Au,
    0x510E527Fu, 0x9B05688Cu, 0x1F83D9ABu, 0x5BE0CD19u
};

constexpr std::array<size_t, 16> MSG_PERM = {
    2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8
};

inline void b3_g(std::array<uint32_t, 16>& st, size_t a, size_t b, size_t c, size_t d,
                 uint32_t mx, uint32_t my) {
    st[a] = st[a] + st[b] + mx;
    st[d] = std::rotr(st[d] ^ st[a], 16);
    st[c] = st[c] + st[d];
    st[b] = std::rotr(st[b] ^ st[c], 12);
    st[a] = st[a] + st[b] + my;
    st[d] = std::rotr(st[d] ^ st[a], 8);
    st[c] = st[c] + st[d];
    st[b] = std::rotr(st[b] ^ st[c], 7);
}

void b3_compress(const std::array<uint32_t, 8>& cv, std::array<uint32_t, 16>& m,
                 uint64_t counter, uint32_t block_len, uint32_t flags,
                 std::array<uint32_t, 8>& out) {
    std::array<uint32_t, 16> st{};
    std::array<uint32_t, 16> mtmp{};
    for (size_t i = 0; i < 8; ++i) {
        st[i] = cv[i];
    }
    st[8] = B3_IV[0];
    st[9] = B3_IV[1];
    st[10] = B3_IV[2];
    st[11] = B3_IV[3];
    st[12] = static_cast<uint32_t>(counter & 0xFFFFFFFFu);
    st[13] = static_cast<uint32_t>((counter >> 32) & 0xFFFFFFFFu);
    st[14] = block_len;
    st[15] = flags;

    for (int r = 0; r < 7; ++r) {
        b3_g(st, 0, 4, 8, 12, m[0], m[1]);
        b3_g(st, 1, 5, 9, 13, m[2], m[3]);
        b3_g(st, 2, 6, 10, 14, m[4], m[5]);
        b3_g(st, 3, 7, 11, 15, m[6], m[7]);
        b3_g(st, 0, 5, 10, 15, m[8], m[9]);
        b3_g(st, 1, 6, 11, 12, m[10], m[11]);
        b3_g(st, 2, 7, 8, 13, m[12], m[13]);
        b3_g(st, 3, 4, 9, 14, m[14], m[15]);
        if (r < 6) {
            for (size_t k = 0; k < 16; ++k) {
                mtmp[k] = m[MSG_PERM[k]];
            }
            m = mtmp;
        }
    }
    for (size_t i = 0; i < 8; ++i) {
        out[i] = st[i] ^ st[i + 8];
    }
}

}  // namespace

int main() {
    constexpr int64_t buf_len = 32768;
    constexpr int64_t n_chunks = buf_len / 1024;
    constexpr int64_t rounds = 60;

    std::vector<uint8_t> buf(static_cast<size_t>(buf_len));
    for (int64_t i = 0; i < buf_len; ++i) {
        buf[static_cast<size_t>(i)] = static_cast<uint8_t>((i * 31 + 17) & 255);
    }

    std::array<uint32_t, 8> last_cv = B3_IV;
    std::array<uint32_t, 8> cv{};
    std::array<uint32_t, 8> new_cv{};
    std::array<uint32_t, 16> m{};
    std::array<uint32_t, 64 * 8> cv_stack{};

    int64_t total_chunks = 0;
    for (int64_t r = 0; r < rounds; ++r) {
        for (int k = 0; k < 8; ++k) {
            uint32_t w = last_cv[static_cast<size_t>(k)];
            auto pos = static_cast<size_t>((r * 997 + static_cast<int64_t>(k) * 4099) % (buf_len - 4));
            buf[pos] ^= static_cast<uint8_t>(w & 255u);
            buf[pos + 1] ^= static_cast<uint8_t>((w >> 8) & 255u);
            buf[pos + 2] ^= static_cast<uint8_t>((w >> 16) & 255u);
            buf[pos + 3] ^= static_cast<uint8_t>((w >> 24) & 255u);
        }
        int sp = 0;
        for (int64_t cidx = 0; cidx < n_chunks; ++cidx) {
            cv = B3_IV;
            int64_t base = cidx * 1024;
            for (int blk = 0; blk < 16; ++blk) {
                int64_t off = base + static_cast<int64_t>(blk) * 64;
                for (size_t wi = 0; wi < 16; ++wi) {
                    auto bo = static_cast<size_t>(off + static_cast<int64_t>(wi) * 4);
                    m[wi] = static_cast<uint32_t>(buf[bo])
                          | (static_cast<uint32_t>(buf[bo + 1]) << 8)
                          | (static_cast<uint32_t>(buf[bo + 2]) << 16)
                          | (static_cast<uint32_t>(buf[bo + 3]) << 24);
                }
                uint32_t fl = 0;
                if (blk == 0) fl |= 1u;
                if (blk == 15) fl |= 2u;
                b3_compress(cv, m, static_cast<uint64_t>(cidx), 64u, fl, new_cv);
                cv = new_cv;
            }
            int64_t total = cidx + 1;
            while ((total & 1) == 0 && sp > 0) {
                sp -= 1;
                size_t l_off = static_cast<size_t>(sp * 8);
                for (size_t k = 0; k < 8; ++k) {
                    m[k] = cv_stack[l_off + k];
                    m[k + 8] = cv[k];
                }
                uint32_t fl = 4u;
                if (cidx == n_chunks - 1 && sp == 0) fl |= 8u;
                b3_compress(B3_IV, m, 0u, 64u, fl, new_cv);
                cv = new_cv;
                total >>= 1;
            }
            size_t s_off = static_cast<size_t>(sp * 8);
            for (size_t k = 0; k < 8; ++k) {
                cv_stack[s_off + k] = cv[k];
            }
            ++sp;
        }
        while (sp > 1) {
            sp -= 1;
            size_t r_off = static_cast<size_t>(sp * 8);
            sp -= 1;
            size_t l_off = static_cast<size_t>(sp * 8);
            for (size_t k = 0; k < 8; ++k) {
                m[k] = cv_stack[l_off + k];
                m[k + 8] = cv_stack[r_off + k];
            }
            uint32_t fl = 4u | (sp == 0 ? 8u : 0u);
            b3_compress(B3_IV, m, 0u, 64u, fl, new_cv);
            for (size_t k = 0; k < 8; ++k) {
                cv_stack[l_off + k] = new_cv[k];
            }
            ++sp;
        }
        for (size_t k = 0; k < 8; ++k) {
            last_cv[k] = cv_stack[k];
        }
        total_chunks += n_chunks;
    }

    std::printf("%lld\n", static_cast<long long>(total_chunks));
    for (size_t w = 0; w < 8; ++w) {
        uint32_t v = last_cv[w];
        std::printf("%02x%02x%02x%02x", v & 255u, (v >> 8) & 255u,
                    (v >> 16) & 255u, (v >> 24) & 255u);
    }
    std::printf("\n");
    return 0;
}
