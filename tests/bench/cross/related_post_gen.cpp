#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_POSTS = 4000;
constexpr int N_TAGS = 96;

}  // namespace

int main() {
    std::array<int64_t, N_TAGS> zipf_cdf{};
    int64_t w_sum = 0;
    for (int t = 0; t < N_TAGS; ++t) {
        w_sum += 100000 / (t + 4);
        zipf_cdf[static_cast<size_t>(t)] = w_sum;
    }

    std::vector<int> post_tag_off(N_POSTS);
    std::vector<int> post_tag_cnt(N_POSTS);
    std::vector<int> post_tags(static_cast<size_t>(N_POSTS) * 6);
    std::array<int, N_TAGS> tag_deg{};

    int pt_len = 0;
    int64_t rng = 44882211;
    for (int p = 0; p < N_POSTS; ++p) {
        auto up = static_cast<size_t>(p);
        post_tag_off[up] = pt_len;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int nt = 3 + static_cast<int>(rng % 4);
        int added = 0;
        while (added < nt) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t rval = rng % w_sum;
            int lo = 0;
            int hi = N_TAGS - 1;
            while (lo < hi) {
                int mid = (lo + hi) / 2;
                if (zipf_cdf[static_cast<size_t>(mid)] <= rval) lo = mid + 1;
                else hi = mid;
            }
            bool dup = false;
            for (int k = 0; k < added; ++k) {
                if (post_tags[static_cast<size_t>(post_tag_off[up] + k)] == lo) {
                    dup = true;
                    break;
                }
            }
            if (!dup) {
                post_tags[static_cast<size_t>(pt_len++)] = lo;
                tag_deg[static_cast<size_t>(lo)]++;
                ++added;
            }
        }
        post_tag_cnt[up] = added;
    }

    std::array<int, N_TAGS + 1> tag_head{};
    std::array<int, N_TAGS> tag_cur{};
    int acc = 0;
    for (size_t t = 0; t < N_TAGS; ++t) {
        tag_head[t] = acc;
        tag_cur[t] = acc;
        acc += tag_deg[t];
    }
    tag_head[N_TAGS] = acc;

    std::vector<int> tag_posts(static_cast<size_t>(acc));
    for (int p = 0; p < N_POSTS; ++p) {
        auto up = static_cast<size_t>(p);
        int off_p = post_tag_off[up];
        int cnt_p = post_tag_cnt[up];
        for (int k = 0; k < cnt_p; ++k) {
            auto tg = static_cast<size_t>(post_tags[static_cast<size_t>(off_p + k)]);
            tag_posts[static_cast<size_t>(tag_cur[tg]++)] = p;
        }
    }

    std::vector<int64_t> counts(N_POSTS, 0);
    std::vector<int> seen(N_POSTS, -1);
    std::vector<int> touched(N_POSTS);

    int64_t total_pairs = 0;
    int64_t ck = 0;
    constexpr std::array<int64_t, 5> mults = {1, 3, 5, 7, 11};
    for (int p = 0; p < N_POSTS; ++p) {
        auto up = static_cast<size_t>(p);
        int off_p = post_tag_off[up];
        int cnt_p = post_tag_cnt[up];
        int n_touched = 0;
        for (int k = 0; k < cnt_p; ++k) {
            auto tg = static_cast<size_t>(post_tags[static_cast<size_t>(off_p + k)]);
            for (int j = tag_head[tg]; j < tag_head[tg + 1]; ++j) {
                int q = tag_posts[static_cast<size_t>(j)];
                if (q != p) {
                    auto uq = static_cast<size_t>(q);
                    if (seen[uq] != p) {
                        seen[uq] = p;
                        counts[uq] = 1;
                        touched[static_cast<size_t>(n_touched++)] = q;
                    } else {
                        counts[uq]++;
                    }
                }
            }
        }
        std::array<int, 5> top_id = {-1, -1, -1, -1, -1};
        std::array<int64_t, 5> top_s = {0, 0, 0, 0, 0};
        for (int ti = 0; ti < n_touched; ++ti) {
            int q = touched[static_cast<size_t>(ti)];
            int64_t key = counts[static_cast<size_t>(q)] * 100000 + (50000 - q);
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
        for (size_t i = 0; i < 5; ++i) {
            if (top_id[i] != -1) {
                ++total_pairs;
                h += static_cast<int64_t>(top_id[i] + 1) *
                     counts[static_cast<size_t>(top_id[i])] * mults[i];
            }
        }
        ck = (ck * 31 + h) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_pairs),
                static_cast<long long>(ck));
    return 0;
}
