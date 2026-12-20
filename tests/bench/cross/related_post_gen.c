#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n_posts = 4000, n_tags = 96;

    int64_t zipf_cdf[96], w_sum = 0;
    for (int t = 0; t < n_tags; t++) { w_sum += 100000 / (t + 4); zipf_cdf[t] = w_sum; }

    int *post_tag_off = (int *)malloc((size_t)n_posts * sizeof(int));
    int *post_tag_cnt = (int *)malloc((size_t)n_posts * sizeof(int));
    int *post_tags = (int *)malloc((size_t)(n_posts * 6) * sizeof(int));
    int tag_deg[96] = {0};

    int pt_len = 0;
    int64_t rng = 44882211;
    for (int p = 0; p < n_posts; p++) {
        post_tag_off[p] = pt_len;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int nt = 3 + (int)(rng % 4), added = 0;
        while (added < nt) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            int64_t rval = rng % w_sum;
            int lo = 0, hi = n_tags - 1;
            while (lo < hi) {
                int mid = (lo + hi) / 2;
                if (zipf_cdf[mid] <= rval) lo = mid + 1; else hi = mid;
            }
            int dup = 0;
            for (int k = 0; k < added; k++) {
                if (post_tags[post_tag_off[p] + k] == lo) { dup = 1; break; }
            }
            if (!dup) {
                post_tags[pt_len++] = lo;
                tag_deg[lo]++;
                added++;
            }
        }
        post_tag_cnt[p] = added;
    }

    int tag_head[97], tag_cur[96], acc = 0;
    for (int t = 0; t < n_tags; t++) { tag_head[t] = acc; tag_cur[t] = acc; acc += tag_deg[t]; }
    tag_head[n_tags] = acc;
    int *tag_posts = (int *)malloc((size_t)acc * sizeof(int));
    for (int p = 0; p < n_posts; p++) {
        int off_p = post_tag_off[p], cnt_p = post_tag_cnt[p];
        for (int k = 0; k < cnt_p; k++) {
            int tg = post_tags[off_p + k];
            tag_posts[tag_cur[tg]++] = p;
        }
    }

    int64_t *counts = (int64_t *)calloc((size_t)n_posts, sizeof(int64_t));
    int *seen = (int *)malloc((size_t)n_posts * sizeof(int));
    int *touched = (int *)malloc((size_t)n_posts * sizeof(int));
    for (int i = 0; i < n_posts; i++) seen[i] = -1;

    int64_t total_pairs = 0, ck = 0;
    const int64_t mults[5] = {1, 3, 5, 7, 11};
    for (int p = 0; p < n_posts; p++) {
        int off_p = post_tag_off[p], cnt_p = post_tag_cnt[p], n_touched = 0;
        for (int k = 0; k < cnt_p; k++) {
            int tg = post_tags[off_p + k];
            for (int j = tag_head[tg]; j < tag_head[tg + 1]; j++) {
                int q = tag_posts[j];
                if (q != p) {
                    if (seen[q] != p) {
                        seen[q] = p; counts[q] = 1; touched[n_touched++] = q;
                    } else {
                        counts[q]++;
                    }
                }
            }
        }
        int top_id[5] = {-1, -1, -1, -1, -1};
        int64_t top_s[5] = {0};
        for (int ti = 0; ti < n_touched; ti++) {
            int q = touched[ti];
            int64_t key = counts[q] * 100000 + (50000 - q);
            if (key > top_s[0]) {
                top_s[4] = top_s[3]; top_id[4] = top_id[3];
                top_s[3] = top_s[2]; top_id[3] = top_id[2];
                top_s[2] = top_s[1]; top_id[2] = top_id[1];
                top_s[1] = top_s[0]; top_id[1] = top_id[0];
                top_s[0] = key; top_id[0] = q;
            } else if (key > top_s[1]) {
                top_s[4] = top_s[3]; top_id[4] = top_id[3];
                top_s[3] = top_s[2]; top_id[3] = top_id[2];
                top_s[2] = top_s[1]; top_id[2] = top_id[1];
                top_s[1] = key; top_id[1] = q;
            } else if (key > top_s[2]) {
                top_s[4] = top_s[3]; top_id[4] = top_id[3];
                top_s[3] = top_s[2]; top_id[3] = top_id[2];
                top_s[2] = key; top_id[2] = q;
            } else if (key > top_s[3]) {
                top_s[4] = top_s[3]; top_id[4] = top_id[3];
                top_s[3] = key; top_id[3] = q;
            } else if (key > top_s[4]) {
                top_s[4] = key; top_id[4] = q;
            }
        }
        int64_t h = 0;
        for (int i = 0; i < 5; i++) {
            if (top_id[i] != -1) { total_pairs++; h += (int64_t)(top_id[i] + 1) * counts[top_id[i]] * mults[i]; }
        }
        ck = (ck * 31 + h) % mod_v;
    }
    printf("%" PRId64 "\n%" PRId64 "\n", total_pairs, ck);
    free(post_tag_off); free(post_tag_cnt); free(post_tags); free(tag_posts);
    free(counts); free(seen); free(touched);
    return 0;
}
