#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

enum { MOD_V = 1000000007, NCHUNKS = 64, WORDS = 64, ARRAY_MAX = 64, NMAPS = 48 };

static inline int64_t popc64(uint64_t x) {
    return (int64_t)__builtin_popcountll(x);
}

static int64_t bits_to_array(const uint64_t *bpool, int64_t boff, int64_t *arr, int64_t aoff) {
    int64_t cnt = 0;
    int64_t w = 0;
    while (w < WORDS) {
        uint64_t word = bpool[boff + w];
        while (word != 0) {
            int64_t tz = (int64_t)__builtin_ctzll(word);
            arr[aoff + cnt] = w * 64 + tz;
            cnt += 1;
            word &= word - 1;
        }
        w += 1;
    }
    return cnt;
}

static void c_copy(int64_t *kind, int64_t *alen, int64_t *arr, uint64_t *bpool, int64_t src, int64_t dst) {
    int64_t k = kind[src];
    kind[dst] = k;
    alen[dst] = alen[src];
    int64_t so = src * 64, doff = dst * 64;
    if (k == 1) {
        int64_t n = alen[src], i = 0;
        while (i < n) { arr[doff + i] = arr[so + i]; i += 1; }
    } else if (k == 2) {
        int64_t w = 0;
        while (w < WORDS) { bpool[doff + w] = bpool[so + w]; w += 1; }
    }
}

static void c_and(int64_t *kind, int64_t *alen, int64_t *arr, uint64_t *bpool, int64_t ia, int64_t ib, int64_t dst) {
    int64_t ka = kind[ia], kb = kind[ib];
    if (ka == 0 || kb == 0) { kind[dst] = 0; alen[dst] = 0; return; }
    int64_t ao_a = ia * 64, ao_b = ib * 64, ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia], lb = alen[ib], i = 0, j = 0, n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + i], vb = arr[ao_b + j];
            if (va < vb) i += 1;
            else if (va > vb) j += 1;
            else { arr[ao_d + n] = va; n += 1; i += 1; j += 1; }
        }
        kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return;
    }
    if (ka == 1 && kb == 2) {
        int64_t la = alen[ia], i = 0, n = 0;
        while (i < la) {
            int64_t v = arr[ao_a + i];
            if ((bpool[ao_b + (v >> 6)] >> (v & 63)) & 1ULL) { arr[ao_d + n] = v; n += 1; }
            i += 1;
        }
        kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return;
    }
    if (ka == 2 && kb == 1) {
        int64_t lb = alen[ib], j = 0, n = 0;
        while (j < lb) {
            int64_t v = arr[ao_b + j];
            if ((bpool[ao_a + (v >> 6)] >> (v & 63)) & 1ULL) { arr[ao_d + n] = v; n += 1; }
            j += 1;
        }
        kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return;
    }
    int64_t card = 0, w = 0;
    while (w < WORDS) {
        uint64_t val = bpool[ao_a + w] & bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += popc64(val);
        w += 1;
    }
    if (card == 0) { kind[dst] = 0; alen[dst] = 0; }
    else if (card <= ARRAY_MAX) { kind[dst] = 1; alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d); }
    else { kind[dst] = 2; alen[dst] = card; }
}

static void c_or(int64_t *kind, int64_t *alen, int64_t *arr, uint64_t *bpool, int64_t ia, int64_t ib, int64_t dst, int64_t *tmp) {
    int64_t ka = kind[ia], kb = kind[ib];
    if (ka == 0) { c_copy(kind, alen, arr, bpool, ib, dst); return; }
    if (kb == 0) { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    int64_t ao_a = ia * 64, ao_b = ib * 64, ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia], lb = alen[ib], i = 0, j = 0, n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + i], vb = arr[ao_b + j];
            if (va < vb) { tmp[n++] = va; i += 1; }
            else if (va > vb) { tmp[n++] = vb; j += 1; }
            else { tmp[n++] = va; i += 1; j += 1; }
        }
        while (i < la) { tmp[n++] = arr[ao_a + i]; i += 1; }
        while (j < lb) { tmp[n++] = arr[ao_b + j]; j += 1; }
        if (n <= ARRAY_MAX) {
            kind[dst] = 1; alen[dst] = n;
            int64_t t = 0; while (t < n) { arr[ao_d + t] = tmp[t]; t += 1; }
        } else {
            kind[dst] = 2; alen[dst] = n;
            int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = 0; w += 1; }
            int64_t t = 0; while (t < n) { int64_t v = tmp[t]; bpool[ao_d + (v >> 6)] |= 1ULL << (v & 63); t += 1; }
        }
        return;
    }
    if (ka == 1 && kb == 2) {
        int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = bpool[ao_b + w]; w += 1; }
        int64_t la = alen[ia], i = 0;
        while (i < la) { int64_t v = arr[ao_a + i]; bpool[ao_d + (v >> 6)] |= 1ULL << (v & 63); i += 1; }
        int64_t card = 0; w = 0; while (w < WORDS) { card += popc64(bpool[ao_d + w]); w += 1; }
        kind[dst] = 2; alen[dst] = card; return;
    }
    if (ka == 2 && kb == 1) {
        int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = bpool[ao_a + w]; w += 1; }
        int64_t lb = alen[ib], j = 0;
        while (j < lb) { int64_t v = arr[ao_b + j]; bpool[ao_d + (v >> 6)] |= 1ULL << (v & 63); j += 1; }
        int64_t card = 0; w = 0; while (w < WORDS) { card += popc64(bpool[ao_d + w]); w += 1; }
        kind[dst] = 2; alen[dst] = card; return;
    }
    int64_t card = 0, w = 0;
    while (w < WORDS) {
        uint64_t val = bpool[ao_a + w] | bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += popc64(val);
        w += 1;
    }
    kind[dst] = 2; alen[dst] = card;
}

static void c_andnot(int64_t *kind, int64_t *alen, int64_t *arr, uint64_t *bpool, int64_t ia, int64_t ib, int64_t dst) {
    int64_t ka = kind[ia], kb = kind[ib];
    if (ka == 0) { kind[dst] = 0; alen[dst] = 0; return; }
    if (kb == 0) { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    int64_t ao_a = ia * 64, ao_b = ib * 64, ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia], lb = alen[ib], i = 0, j = 0, n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + i], vb = arr[ao_b + j];
            if (va < vb) { arr[ao_d + n++] = va; i += 1; }
            else if (va > vb) { j += 1; }
            else { i += 1; j += 1; }
        }
        while (i < la) { arr[ao_d + n++] = arr[ao_a + i]; i += 1; }
        kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return;
    }
    if (ka == 1 && kb == 2) {
        int64_t la = alen[ia], i = 0, n = 0;
        while (i < la) {
            int64_t v = arr[ao_a + i];
            if (((bpool[ao_b + (v >> 6)] >> (v & 63)) & 1ULL) == 0) arr[ao_d + n++] = v;
            i += 1;
        }
        kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return;
    }
    int64_t card = 0;
    if (ka == 2 && kb == 1) {
        int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = bpool[ao_a + w]; w += 1; }
        int64_t lb = alen[ib], j = 0;
        while (j < lb) { int64_t v = arr[ao_b + j]; bpool[ao_d + (v >> 6)] &= ~(1ULL << (v & 63)); j += 1; }
        w = 0; while (w < WORDS) { card += popc64(bpool[ao_d + w]); w += 1; }
    } else {
        int64_t w = 0;
        while (w < WORDS) {
            uint64_t val = bpool[ao_a + w] & ~bpool[ao_b + w];
            bpool[ao_d + w] = val;
            card += popc64(val);
            w += 1;
        }
    }
    if (card == 0) { kind[dst] = 0; alen[dst] = 0; }
    else if (card <= ARRAY_MAX) { kind[dst] = 1; alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d); }
    else { kind[dst] = 2; alen[dst] = card; }
}

static void c_xor(int64_t *kind, int64_t *alen, int64_t *arr, uint64_t *bpool, int64_t ia, int64_t ib, int64_t dst, int64_t *tmp) {
    int64_t ka = kind[ia], kb = kind[ib];
    if (ka == 0) { c_copy(kind, alen, arr, bpool, ib, dst); return; }
    if (kb == 0) { c_copy(kind, alen, arr, bpool, ia, dst); return; }
    int64_t ao_a = ia * 64, ao_b = ib * 64, ao_d = dst * 64;
    if (ka == 1 && kb == 1) {
        int64_t la = alen[ia], lb = alen[ib], i = 0, j = 0, n = 0;
        while (i < la && j < lb) {
            int64_t va = arr[ao_a + i], vb = arr[ao_b + j];
            if (va < vb) { tmp[n++] = va; i += 1; }
            else if (va > vb) { tmp[n++] = vb; j += 1; }
            else { i += 1; j += 1; }
        }
        while (i < la) { tmp[n++] = arr[ao_a + i]; i += 1; }
        while (j < lb) { tmp[n++] = arr[ao_b + j]; j += 1; }
        if (n == 0) { kind[dst] = 0; alen[dst] = 0; }
        else if (n <= ARRAY_MAX) {
            kind[dst] = 1; alen[dst] = n;
            int64_t t = 0; while (t < n) { arr[ao_d + t] = tmp[t]; t += 1; }
        } else {
            kind[dst] = 2; alen[dst] = n;
            int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = 0; w += 1; }
            int64_t t = 0; while (t < n) { int64_t v = tmp[t]; bpool[ao_d + (v >> 6)] |= 1ULL << (v & 63); t += 1; }
        }
        return;
    }
    if (ka == 1 && kb == 2) {
        int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = bpool[ao_b + w]; w += 1; }
        int64_t la = alen[ia], i = 0;
        while (i < la) { int64_t v = arr[ao_a + i]; bpool[ao_d + (v >> 6)] ^= 1ULL << (v & 63); i += 1; }
    } else if (ka == 2 && kb == 1) {
        int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = bpool[ao_a + w]; w += 1; }
        int64_t lb = alen[ib], j = 0;
        while (j < lb) { int64_t v = arr[ao_b + j]; bpool[ao_d + (v >> 6)] ^= 1ULL << (v & 63); j += 1; }
    } else {
        int64_t w = 0; while (w < WORDS) { bpool[ao_d + w] = bpool[ao_a + w] ^ bpool[ao_b + w]; w += 1; }
    }
    int64_t card = 0, w = 0;
    while (w < WORDS) { card += popc64(bpool[ao_d + w]); w += 1; }
    if (card == 0) { kind[dst] = 0; alen[dst] = 0; }
    else if (card <= ARRAY_MAX) { kind[dst] = 1; alen[dst] = bits_to_array(bpool, ao_d, arr, ao_d); }
    else { kind[dst] = 2; alen[dst] = card; }
}

static int64_t c_rank(const int64_t *kind, const int64_t *alen, const int64_t *arr, const uint64_t *bpool, int64_t idx, int64_t limit) {
    int64_t k = kind[idx];
    if (k == 0) return 0;
    int64_t off = idx * 64;
    if (k == 1) {
        int64_t lo = 0, hi = alen[idx];
        while (lo < hi) {
            int64_t mid = (lo + hi) >> 1;
            if (arr[off + mid] <= limit) lo = mid + 1; else hi = mid;
        }
        return lo;
    }
    int64_t full_w = limit >> 6, rem = limit & 63, r = 0, w = 0;
    while (w < full_w) { r += popc64(bpool[off + w]); w += 1; }
    uint64_t mask = rem == 63 ? ~0ULL : ((1ULL << (rem + 1)) - 1ULL);
    r += popc64(bpool[off + full_w] & mask);
    return r;
}

int main(void) {
    const int64_t n_slots = NMAPS * NCHUNKS + 2;
    const int64_t res1 = NMAPS * NCHUNKS;
    const int64_t res2 = res1 + 1;

    int64_t *kind = (int64_t *)calloc((size_t)n_slots, sizeof(int64_t));
    int64_t *alen = (int64_t *)calloc((size_t)n_slots, sizeof(int64_t));
    int64_t *arr = (int64_t *)calloc((size_t)(n_slots * 64), sizeof(int64_t));
    uint64_t *bpool = (uint64_t *)calloc((size_t)(n_slots * 64), sizeof(uint64_t));
    int64_t tmp[128];
    if (!kind || !alen || !arr || !bpool) return 1;

    int64_t rng = 76543219;
    int64_t bi = 0;
    while (bi < NMAPS) {
        int64_t c = 0;
        while (c < NCHUNKS) {
            int64_t slot = bi * NCHUNKS + c, soff = slot * 64;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            int64_t mode = (bi + c + (rng >> 12)) % 5;
            if (mode == 0) {
                kind[slot] = 0; alen[slot] = 0;
            } else if (mode == 1 || mode == 2) {
                int64_t cnt = 12 + ((rng >> 4) % 45), k = 0;
                while (k < cnt) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    int64_t v = (rng >> 8) & 4095;
                    bpool[soff + (v >> 6)] |= 1ULL << (v & 63);
                    k += 1;
                }
                kind[slot] = 1;
                alen[slot] = bits_to_array(bpool, soff, arr, soff);
            } else {
                int64_t cnt = 180 + ((rng >> 4) % 1020), card = 0, k = 0;
                while (k < cnt) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    int64_t v = (rng >> 8) & 4095;
                    int64_t w = v >> 6;
                    uint64_t m = 1ULL << (v & 63);
                    if ((bpool[soff + w] & m) == 0) { bpool[soff + w] |= m; card += 1; }
                    k += 1;
                }
                if (card <= ARRAY_MAX) { kind[slot] = 1; alen[slot] = bits_to_array(bpool, soff, arr, soff); }
                else { kind[slot] = 2; alen[slot] = card; }
            }
            c += 1;
        }
        bi += 1;
    }

    int64_t total_card = 0, ck = 0, q = 0;
    while (q < 600) {
        int64_t a = (q * 7 + 3) % NMAPS;
        int64_t b = (q * 13 + 11) % NMAPS;
        int64_t c_idx = (q * 19 + 5) % NMAPS;
        int64_t op = q & 3;
        int64_t limit_val = (q * 4093 + 127) & 4095;
        int64_t q_card = 0, q_rank = 0, q_kinds = 0, ch = 0;
        while (ch < NCHUNKS) {
            int64_t sa = a * NCHUNKS + ch, sb = b * NCHUNKS + ch;
            if (op == 0) c_and(kind, alen, arr, bpool, sa, sb, res1);
            else if (op == 1) c_or(kind, alen, arr, bpool, sa, sb, res1, tmp);
            else if (op == 2) c_andnot(kind, alen, arr, bpool, sa, sb, res1);
            else c_xor(kind, alen, arr, bpool, sa, sb, res1, tmp);
            int64_t out_slot = res1;
            if ((q & 1) == 0) {
                int64_t sc = c_idx * NCHUNKS + ch;
                c_and(kind, alen, arr, bpool, res1, sc, res2);
                out_slot = res2;
            }
            q_card += alen[out_slot];
            q_rank += c_rank(kind, alen, arr, bpool, out_slot, limit_val);
            q_kinds = (q_kinds * 3 + kind[out_slot]) % 997;
            ch += 1;
        }
        total_card += q_card;
        ck = (ck * 31 + q_card * 17 + q_rank * 7 + q_kinds) % MOD_V;
        q += 1;
    }

    printf("%lld\n%lld\n", (long long)total_card, (long long)ck);
    free(kind); free(alen); free(arr); free(bpool);
    return 0;
}
