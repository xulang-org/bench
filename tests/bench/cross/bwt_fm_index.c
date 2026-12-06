#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n = 16384;
    const int n_occ = (n / 64) + 1;
    const int n_queries = 40000;

    int32_t *text = (int32_t *)malloc((size_t)n * sizeof(int32_t));
    int32_t *sa = (int32_t *)malloc((size_t)n * sizeof(int32_t));
    int32_t *rk = (int32_t *)malloc((size_t)n * sizeof(int32_t));
    int32_t *tmp_sa = (int32_t *)malloc((size_t)n * sizeof(int32_t));
    int32_t *tmp_rk = (int32_t *)malloc((size_t)n * sizeof(int32_t));
    int32_t *cnt = (int32_t *)calloc((size_t)n, sizeof(int32_t));
    int32_t *bwt = (int32_t *)malloc((size_t)n * sizeof(int32_t));
    int32_t *occ = (int32_t *)calloc((size_t)(n_occ * 5), sizeof(int32_t));

    int64_t rng = 112233445;
    for (int i = 0; i < n - 1; i++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        if ((i & 31) < 16) {
            text[i] = 1 + (int32_t)(((i >> 1) + (rng & 1)) & 3);
        } else {
            text[i] = 1 + (int32_t)((rng >> 8) & 3);
        }
    }
    text[n - 1] = 0;

    for (int i = 0; i < n; i++) {
        sa[i] = i;
        rk[i] = text[i];
    }

    int k = 1, alpha = 5;
    while (k < n) {
        int p = 0;
        for (int i = n - k; i < n; i++) tmp_sa[p++] = i;
        for (int i = 0; i < n; i++) {
            if (sa[i] >= k) tmp_sa[p++] = sa[i] - k;
        }
        for (int i = 0; i < alpha; i++) cnt[i] = 0;
        for (int i = 0; i < n; i++) cnt[rk[tmp_sa[i]]]++;
        for (int i = 1; i < alpha; i++) cnt[i] += cnt[i - 1];
        for (int i = n - 1; i >= 0; i--) {
            int32_t s = tmp_sa[i];
            int32_t c = rk[s];
            cnt[c]--;
            sa[cnt[c]] = s;
        }
        tmp_rk[sa[0]] = 0;
        int classes = 1;
        for (int i = 1; i < n; i++) {
            int32_t cur = sa[i], prev = sa[i - 1];
            int32_t cur2 = (cur + k < n) ? rk[cur + k] : -1;
            int32_t prev2 = (prev + k < n) ? rk[prev + k] : -1;
            if (rk[cur] != rk[prev] || cur2 != prev2) classes++;
            tmp_rk[cur] = classes - 1;
        }
        memcpy(rk, tmp_rk, (size_t)n * sizeof(int32_t));
        alpha = classes;
        if (alpha == n) break;
        k *= 2;
    }

    int32_t c_tbl[6] = {0};
    for (int i = 0; i < n; i++) {
        int32_t s = sa[i];
        int32_t ch = (s == 0) ? text[n - 1] : text[s - 1];
        bwt[i] = ch;
        c_tbl[ch + 1]++;
    }
    for (int i = 1; i < 6; i++) c_tbl[i] += c_tbl[i - 1];

    int32_t running[5] = {0};
    for (int i = 0; i < n; i++) {
        if ((i & 63) == 0) {
            int blk = (i >> 6) * 5;
            for (int s = 0; s < 5; s++) occ[blk + s] = running[s];
        }
        running[bwt[i]]++;
    }
    int blk_end = (n >> 6) * 5;
    for (int s = 0; s < 5; s++) occ[blk_end + s] = running[s];

    int32_t pat[16];
    int64_t total_matches = 0, ck = 0;
    for (int qi = 0; qi < n_queries; qi++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int plen = 8 + (int)((rng >> 8) % 9);
        if ((qi & 3) != 0) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            int start = (int)(rng % (n - 1 - plen));
            for (int i = 0; i < plen; i++) pat[i] = text[start + i];
            if ((qi & 7) == 0) pat[plen / 2] = 1 + ((pat[plen / 2] + 1) & 3);
        } else {
            for (int i = 0; i < plen; i++) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                pat[i] = 1 + (int)((rng >> 8) & 3);
            }
        }
        int lo = 0, hi = n;
        for (int pi = plen - 1; pi >= 0 && lo < hi; pi--) {
            int ch = pat[pi];
            int cnt_l = occ[(lo >> 6) * 5 + ch];
            for (int idx = lo & ~63; idx < lo; idx++) {
                if (bwt[idx] == ch) cnt_l++;
            }
            int cnt_h = occ[(hi >> 6) * 5 + ch];
            for (int idx = hi & ~63; idx < hi; idx++) {
                if (bwt[idx] == ch) cnt_h++;
            }
            lo = c_tbl[ch] + cnt_l;
            hi = c_tbl[ch] + cnt_h;
        }
        int64_t matches = hi - lo;
        if (matches > 0) {
            total_matches += matches;
            ck = (ck * 31 + matches * 17 + sa[lo]) % mod_v;
        } else {
            ck = (ck * 31 + 1) % mod_v;
        }
    }
    printf("%" PRId64 "\n%" PRId64 "\n", total_matches, ck);
    free(text); free(sa); free(rk); free(tmp_sa); free(tmp_rk); free(cnt); free(bwt); free(occ);
    return 0;
}
