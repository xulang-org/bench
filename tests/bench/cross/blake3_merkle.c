#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static const uint32_t B3_IV[8] = {
    0x6A09E667u, 0xBB67AE85u, 0x3C6EF372u, 0xA54FF53Au,
    0x510E527Fu, 0x9B05688Cu, 0x1F83D9ABu, 0x5BE0CD19u
};

static const int MSG_PERM[16] = {
    2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8
};

static inline uint32_t rotr32(uint32_t x, unsigned n) {
    return (x >> n) | (x << (32u - n));
}

static inline void b3_g(uint32_t st[16], int a, int b, int c, int d, uint32_t mx, uint32_t my) {
    st[a] = st[a] + st[b] + mx;
    st[d] = rotr32(st[d] ^ st[a], 16u);
    st[c] = st[c] + st[d];
    st[b] = rotr32(st[b] ^ st[c], 12u);
    st[a] = st[a] + st[b] + my;
    st[d] = rotr32(st[d] ^ st[a], 8u);
    st[c] = st[c] + st[d];
    st[b] = rotr32(st[b] ^ st[c], 7u);
}

static void b3_compress(const uint32_t cv[8], uint32_t m[16], uint64_t counter, uint32_t block_len, uint32_t flags, uint32_t out[8]) {
    uint32_t st[16];
    uint32_t mtmp[16];
    int i = 0;
    while (i < 8) {
        st[i] = cv[i];
        i += 1;
    }
    st[8] = B3_IV[0];
    st[9] = B3_IV[1];
    st[10] = B3_IV[2];
    st[11] = B3_IV[3];
    st[12] = (uint32_t)(counter & 0xFFFFFFFFu);
    st[13] = (uint32_t)((counter >> 32) & 0xFFFFFFFFu);
    st[14] = block_len;
    st[15] = flags;

    int r = 0;
    while (r < 7) {
        b3_g(st, 0, 4, 8, 12, m[0], m[1]);
        b3_g(st, 1, 5, 9, 13, m[2], m[3]);
        b3_g(st, 2, 6, 10, 14, m[4], m[5]);
        b3_g(st, 3, 7, 11, 15, m[6], m[7]);
        b3_g(st, 0, 5, 10, 15, m[8], m[9]);
        b3_g(st, 1, 6, 11, 12, m[10], m[11]);
        b3_g(st, 2, 7, 8, 13, m[12], m[13]);
        b3_g(st, 3, 4, 9, 14, m[14], m[15]);
        if (r < 6) {
            int k = 0;
            while (k < 16) {
                mtmp[k] = m[MSG_PERM[k]];
                k += 1;
            }
            k = 0;
            while (k < 16) {
                m[k] = mtmp[k];
                k += 1;
            }
        }
        r += 1;
    }
    i = 0;
    while (i < 8) {
        out[i] = st[i] ^ st[i + 8];
        i += 1;
    }
}

int main(void) {
    const int64_t buf_len = 32768;
    const int64_t n_chunks = buf_len / 1024;
    const int64_t rounds = 60;
    uint8_t *buf = (uint8_t *)malloc((size_t)buf_len);
    if (!buf) return 1;
    int64_t i = 0;
    while (i < buf_len) {
        buf[i] = (uint8_t)((i * 31 + 17) & 255);
        i += 1;
    }

    uint32_t last_cv[8];
    uint32_t cv[8];
    uint32_t new_cv[8];
    uint32_t m[16];
    uint32_t cv_stack[64 * 8];
    int k = 0;
    while (k < 8) {
        last_cv[k] = B3_IV[k];
        k += 1;
    }

    int64_t total_chunks = 0;
    int64_t r = 0;
    while (r < rounds) {
        k = 0;
        while (k < 8) {
            uint32_t w = last_cv[k];
            int64_t pos = (r * 997 + (int64_t)k * 4099) % (buf_len - 4);
            buf[pos] ^= (uint8_t)(w & 255u);
            buf[pos + 1] ^= (uint8_t)((w >> 8) & 255u);
            buf[pos + 2] ^= (uint8_t)((w >> 16) & 255u);
            buf[pos + 3] ^= (uint8_t)((w >> 24) & 255u);
            k += 1;
        }
        int sp = 0;
        int64_t cidx = 0;
        while (cidx < n_chunks) {
            k = 0;
            while (k < 8) { cv[k] = B3_IV[k]; k += 1; }
            int64_t base = cidx * 1024;
            int blk = 0;
            while (blk < 16) {
                int64_t off = base + (int64_t)blk * 64;
                int wi = 0;
                while (wi < 16) {
                    int64_t bo = off + (int64_t)wi * 4;
                    m[wi] = (uint32_t)buf[bo]
                          | ((uint32_t)buf[bo + 1] << 8)
                          | ((uint32_t)buf[bo + 2] << 16)
                          | ((uint32_t)buf[bo + 3] << 24);
                    wi += 1;
                }
                uint32_t fl = 0;
                if (blk == 0) fl |= 1u;
                if (blk == 15) fl |= 2u;
                b3_compress(cv, m, (uint64_t)cidx, 64u, fl, new_cv);
                k = 0;
                while (k < 8) { cv[k] = new_cv[k]; k += 1; }
                blk += 1;
            }
            int64_t total = cidx + 1;
            while ((total & 1) == 0 && sp > 0) {
                sp -= 1;
                int l_off = sp * 8;
                k = 0;
                while (k < 8) {
                    m[k] = cv_stack[l_off + k];
                    m[k + 8] = cv[k];
                    k += 1;
                }
                uint32_t fl = 4u;
                if (cidx == n_chunks - 1 && sp == 0) fl |= 8u;
                b3_compress(B3_IV, m, 0u, 64u, fl, new_cv);
                k = 0;
                while (k < 8) { cv[k] = new_cv[k]; k += 1; }
                total >>= 1;
            }
            int s_off = sp * 8;
            k = 0;
            while (k < 8) { cv_stack[s_off + k] = cv[k]; k += 1; }
            sp += 1;
            cidx += 1;
        }
        while (sp > 1) {
            sp -= 1;
            int r_off = sp * 8;
            sp -= 1;
            int l_off = sp * 8;
            k = 0;
            while (k < 8) {
                m[k] = cv_stack[l_off + k];
                m[k + 8] = cv_stack[r_off + k];
                k += 1;
            }
            uint32_t fl = 4u | (sp == 0 ? 8u : 0u);
            b3_compress(B3_IV, m, 0u, 64u, fl, new_cv);
            k = 0;
            while (k < 8) { cv_stack[l_off + k] = new_cv[k]; k += 1; }
            sp += 1;
        }
        k = 0;
        while (k < 8) { last_cv[k] = cv_stack[k]; k += 1; }
        total_chunks += n_chunks;
        r += 1;
    }

    printf("%lld\n", (long long)total_chunks);
    int w = 0;
    while (w < 8) {
        uint32_t v = last_cv[w];
        printf("%02x%02x%02x%02x", v & 255u, (v >> 8) & 255u, (v >> 16) & 255u, (v >> 24) & 255u);
        w += 1;
    }
    printf("\n");
    free(buf);
    return 0;
}
