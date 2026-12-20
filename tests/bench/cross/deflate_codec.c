#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int64_t rev_bits(int64_t val, int nbits) {
    int64_t v = val, r = 0;
    for (int i = 0; i < nbits; i++) {
        r = (r << 1) | (v & 1);
        v >>= 1;
    }
    return r;
}

static void put_bits(int64_t *out, int64_t *out_len, int64_t *bit_buf, int64_t *bit_cnt, int64_t code, int64_t nbits) {
    int64_t bb = *bit_buf | (code << *bit_cnt);
    int64_t bc = *bit_cnt + nbits;
    while (bc >= 8) {
        out[(*out_len)++] = bb & 255;
        bb >>= 8;
        bc -= 8;
    }
    *bit_buf = bb;
    *bit_cnt = bc;
}

static int64_t get_bits(const int64_t *inp, int64_t inp_len, int64_t *byte_pos, int64_t *bit_buf, int64_t *bit_cnt, int64_t nbits) {
    while (*bit_cnt < nbits) {
        int64_t b = (*byte_pos < inp_len) ? inp[(*byte_pos)++] : 0;
        *bit_buf |= b << *bit_cnt;
        *bit_cnt += 8;
    }
    int64_t res = *bit_buf & ((1LL << nbits) - 1);
    *bit_buf >>= nbits;
    *bit_cnt -= nbits;
    return res;
}

int main(void) {
    const int64_t mod_v = 1000000007LL;
    const int blk_size = 16384, n_blocks = 16, ht_size = 4096, max_chain = 16;

    int64_t sym_code[288], sym_len[288];
    for (int64_t s = 0; s <= 287; s++) {
        if (s <= 143) { sym_code[s] = rev_bits(48 + s, 8); sym_len[s] = 8; }
        else if (s <= 255) { sym_code[s] = rev_bits(400 + (s - 144), 9); sym_len[s] = 9; }
        else if (s <= 279) { sym_code[s] = rev_bits(s - 256, 7); sym_len[s] = 7; }
        else { sym_code[s] = rev_bits(192 + (s - 280), 8); sym_len[s] = 8; }
    }

    const int64_t len_base[29] = {3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258};
    const int64_t len_extra[29] = {0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0};
    const int64_t dist_base[30] = {1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577};
    const int64_t dist_extra[30] = {0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13};

    int64_t dec_lut[512];
    for (int i = 0; i < 512; i++) dec_lut[i] = -1;
    for (int64_t s = 0; s <= 287; s++) {
        int64_t nb = sym_len[s], rc = sym_code[s], step = 1LL << nb;
        for (int64_t v = rc; v < 512; v += step) dec_lut[v] = (s << 4) | nb;
    }

    int64_t *src = (int64_t *)malloc((size_t)blk_size * sizeof(int64_t));
    int64_t *dec = (int64_t *)malloc((size_t)blk_size * sizeof(int64_t));
    int64_t *enc = (int64_t *)malloc((size_t)(blk_size * 2) * sizeof(int64_t));
    int *head = (int *)malloc((size_t)ht_size * sizeof(int));
    int *prev = (int *)malloc((size_t)blk_size * sizeof(int));

    int64_t rng = 11223344LL, total_bits = 0, ck = 0;

    for (int pass = 0; pass < 4; pass++) {
        for (int bi = 0; bi < n_blocks; bi++) {
            for (int i = 0; i < blk_size; i++) {
                if ((i & 63) < 40) {
                    int64_t v = 97 + ((i + bi * 3 + pass) % 24);
                    if ((i & 7) == 0) v = 32;
                    if ((i & 15) == 15) v = 58;
                    src[i] = v;
                } else {
                    rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                    src[i] = (rng >> 8) & 127;
                }
            }
            for (int i = 0; i < ht_size; i++) head[i] = -1;
            int64_t enc_len = 0, bit_buf = 0, bit_cnt = 0;
            int pos = 0;
            while (pos < blk_size) {
                int best_len = 0, best_dist = 0;
                if (pos + 3 <= blk_size) {
                    int h = (int)(((src[pos] * 31 + src[pos + 1]) * 31 + src[pos + 2]) & 4095);
                    int cand = head[h];
                    prev[pos] = cand;
                    head[h] = pos;
                    int steps = 0;
                    while (cand >= 0 && steps < max_chain) {
                        int dist = pos - cand;
                        if (dist > 0 && dist <= 32768) {
                            int ml = 0;
                            int max_l = blk_size - pos;
                            if (max_l > 258) max_l = 258;
                            while (ml < max_l && src[cand + ml] == src[pos + ml]) ml++;
                            if (ml >= 3 && ml > best_len) {
                                best_len = ml; best_dist = dist;
                                if (best_len == 258) break;
                            }
                        }
                        cand = prev[cand];
                        steps++;
                    }
                }
                if (best_len >= 3) {
                    int li = 0;
                    while (li < 28 && len_base[li + 1] <= best_len) li++;
                    int lsym = 257 + li;
                    put_bits(enc, &enc_len, &bit_buf, &bit_cnt, sym_code[lsym], sym_len[lsym]);
                    if (len_extra[li] > 0) put_bits(enc, &enc_len, &bit_buf, &bit_cnt, best_len - len_base[li], len_extra[li]);
                    int di = 0;
                    while (di < 29 && dist_base[di + 1] <= best_dist) di++;
                    put_bits(enc, &enc_len, &bit_buf, &bit_cnt, rev_bits(di, 5), 5);
                    if (dist_extra[di] > 0) put_bits(enc, &enc_len, &bit_buf, &bit_cnt, best_dist - dist_base[di], dist_extra[di]);
                    int end_pos = pos + best_len;
                    for (int p2 = pos + 1; p2 < end_pos && p2 + 3 <= blk_size; p2++) {
                        int h2 = (int)(((src[p2] * 31 + src[p2 + 1]) * 31 + src[p2 + 2]) & 4095);
                        prev[p2] = head[h2];
                        head[h2] = p2;
                    }
                    pos = end_pos;
                } else {
                    int64_t lit = src[pos++];
                    put_bits(enc, &enc_len, &bit_buf, &bit_cnt, sym_code[lit], sym_len[lit]);
                }
            }
            put_bits(enc, &enc_len, &bit_buf, &bit_cnt, sym_code[256], sym_len[256]);
            total_bits += enc_len * 8 + bit_cnt;
            if (bit_cnt > 0) enc[enc_len++] = bit_buf & 255;

            int64_t byte_pos = 0, elen = enc_len;
            bit_buf = 0; bit_cnt = 0;
            int dpos = 0;
            for (;;) {
                while (bit_cnt < 9 && byte_pos < elen) {
                    bit_buf |= enc[byte_pos++] << bit_cnt;
                    bit_cnt += 8;
                }
                int64_t entry = dec_lut[bit_buf & 511];
                int64_t sym = entry >> 4, nb = entry & 15;
                bit_buf >>= nb; bit_cnt -= nb;
                if (sym < 256) {
                    dec[dpos++] = sym;
                } else if (sym == 256) {
                    break;
                } else {
                    int li = (int)(sym - 257);
                    int64_t mlen = len_base[li];
                    if (len_extra[li] > 0) mlen += get_bits(enc, elen, &byte_pos, &bit_buf, &bit_cnt, len_extra[li]);
                    int di = (int)rev_bits(get_bits(enc, elen, &byte_pos, &bit_buf, &bit_cnt, 5), 5);
                    int64_t mdist = dist_base[di];
                    if (dist_extra[di] > 0) mdist += get_bits(enc, elen, &byte_pos, &bit_buf, &bit_cnt, dist_extra[di]);
                    for (int64_t k = 0; k < mlen; k++) { dec[dpos] = dec[dpos - mdist]; dpos++; }
                }
            }
            if (dpos != blk_size) { free(src); free(dec); free(enc); free(head); free(prev); return 1; }
            int64_t h_blk = elen;
            for (int i = 0; i < blk_size; i++) {
                if (dec[i] != src[i]) { free(src); free(dec); free(enc); free(head); free(prev); return 1; }
                if ((i & 7) == 0) h_blk = (h_blk * 131 + dec[i]) % mod_v;
            }
            ck = (ck * 31 + h_blk) % mod_v;
        }
    }

    free(src); free(dec); free(enc); free(head); free(prev);
    printf("%" PRId64 "\n%" PRId64 "\n", total_bits, ck);
    return 0;
}
