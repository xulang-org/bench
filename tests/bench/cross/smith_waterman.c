#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n_pairs = 120;
    const int seq_len = 256;
    const int64_t match_s = 3;
    const int64_t mismatch_s = -2;
    const int64_t gap_open = -5;
    const int64_t gap_ext = -1;

    int64_t seq_a[256], seq_b[256];
    int64_t h_prev[257], h_curr[257], e_row[257];
    int64_t rng = 192837465;
    int64_t total_best = 0, ck = 0;

    for (int pair = 0; pair < n_pairs; pair++) {
        for (int i = 0; i < seq_len; i++) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            int64_t b = (rng >> 8) & 3;
            seq_a[i] = b;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            if ((rng % 5) == 0) {
                seq_b[i] = (b + 1 + ((rng >> 4) % 3)) & 3;
            } else {
                seq_b[i] = b;
            }
        }
        for (int i = 0; i <= seq_len; i++) {
            h_prev[i] = 0;
            e_row[i] = -1000000;
        }
        int64_t best_score = 0, best_end_i = 0, best_end_j = 0;
        for (int r = 1; r <= seq_len; r++) {
            int64_t ai = seq_a[r - 1];
            h_curr[0] = 0;
            int64_t f = -1000000;
            for (int c = 1; c <= seq_len; c++) {
                int64_t sub = (ai == seq_b[c - 1]) ? match_s : mismatch_s;
                int64_t e1 = h_prev[c] + gap_open;
                int64_t e2 = e_row[c] + gap_ext;
                int64_t ev = (e2 > e1) ? e2 : e1;
                e_row[c] = ev;

                int64_t f1 = h_curr[c - 1] + gap_open;
                int64_t f2 = f + gap_ext;
                f = (f2 > f1) ? f2 : f1;

                int64_t hv = h_prev[c - 1] + sub;
                if (ev > hv) hv = ev;
                if (f > hv) hv = f;
                if (hv < 0) hv = 0;
                h_curr[c] = hv;
                if (hv > best_score) {
                    best_score = hv;
                    best_end_i = r;
                    best_end_j = c;
                }
            }
            memcpy(h_prev, h_curr, sizeof(h_prev));
        }
        total_best += best_score;
        ck = (ck * 31 + best_score * 17 + best_end_i * 7 + best_end_j) % mod_v;
    }
    printf("%" PRId64 "\n%" PRId64 "\n", total_best, ck);
    return 0;
}
