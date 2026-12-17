#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

int64_t ilog2_x1000(int64_t x, const std::array<int64_t, 16>& lut) {
    int64_t b = 0;
    int64_t t = x;
    while (t >= 2) {
        t >>= 1;
        b++;
    }
    int64_t frac = ((x - (1LL << b)) << 4) >> b;
    return b * 1000LL + lut[frac];
}

}  // namespace

int main() {
    constexpr int n_docs = 6000;
    constexpr int vocab = 2048;
    uint64_t rng = 777654321ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    constexpr std::array<int64_t, 16> lut = {0, 87, 170, 248, 322, 392, 459, 524, 585, 644, 700, 755, 807, 858, 907, 954};

    std::vector<int64_t> doc_len(n_docs, 0);
    std::vector<int64_t> scores(n_docs, 0);
    std::vector<int64_t> stamp(n_docs, 0);
    std::vector<int> touched(n_docs);

    std::vector<int64_t> df(vocab, 0);
    std::vector<int> post_off(vocab + 1, 0);
    std::vector<int> cur(vocab);
    std::vector<int64_t> idf(vocab, 0);

    int raw_cap = n_docs * 56;
    std::vector<int> raw_d(raw_cap);
    std::vector<int> raw_t(raw_cap);
    std::vector<int64_t> raw_f(raw_cap);
    int raw_len = 0;
    std::array<int, 64> tmp{};

    int64_t total_len = 0;
    for (int d = 0; d < n_docs; d++) {
        int dl = static_cast<int>(24 + (next_rng() % 32));
        doc_len[d] = dl;
        total_len += dl;
        for (int j = 0; j < dl; j++) {
            int term = 0;
            if ((next_rng() % 3) == 0) {
                term = static_cast<int>(next_rng() % 64);
            } else {
                term = 64 + static_cast<int>(next_rng() % (vocab - 64));
            }
            tmp[j] = term;
        }
        for (int j = 1; j < dl; j++) {
            int key = tmp[j];
            int p = j - 1;
            while (p >= 0 && tmp[p] > key) {
                tmp[p + 1] = tmp[p];
                p--;
            }
            tmp[p + 1] = key;
        }
        int j = 0;
        while (j < dl) {
            int term = tmp[j];
            int cnt = 1;
            while (j + cnt < dl && tmp[j + cnt] == term) cnt++;
            df[term]++;
            raw_d[raw_len] = d;
            raw_t[raw_len] = term;
            raw_f[raw_len] = cnt;
            raw_len++;
            j += cnt;
        }
    }

    for (int t = 0; t < vocab; t++) {
        post_off[t + 1] = post_off[t] + static_cast<int>(df[t]);
        cur[t] = post_off[t];
    }
    int total_p = post_off[vocab];
    std::vector<int> post_doc(total_p);
    std::vector<int64_t> post_tf(total_p);
    for (int i = 0; i < raw_len; i++) {
        int term = raw_t[i];
        int idx = cur[term];
        post_doc[idx] = raw_d[i];
        post_tf[idx] = raw_f[i];
        cur[term] = idx + 1;
    }

    for (int t = 0; t < vocab; t++) {
        if (df[t] > 0) {
            int64_t ratio_x1024 = ((static_cast<int64_t>(n_docs) - df[t]) * 2LL + 1LL) * 1024LL / (df[t] * 2LL + 1LL) + 1024LL;
            idf[t] = ilog2_x1000(ratio_x1024, lut) - 10000LL;
        }
    }

    int64_t avgdl_x100 = (total_len * 100LL) / static_cast<int64_t>(n_docs);
    std::vector<int64_t> dl_norm(n_docs);
    for (int d = 0; d < n_docs; d++) {
        dl_norm[d] = 250LL + (750LL * doc_len[d] * 100LL) / avgdl_x100;
    }

    std::array<int, 5> qterms{};
    std::array<int, 10> top_d{};
    std::array<int64_t, 10> top_s{};
    int64_t total_hits = 0;
    int64_t ck = 0;

    for (int64_t q = 1; q <= 2000; q++) {
        int qn = 3 + static_cast<int>(next_rng() % 3);
        qterms[0] = static_cast<int>(next_rng() % 64);
        for (int j = 1; j < qn; j++) {
            qterms[j] = 64 + static_cast<int>(next_rng() % (vocab - 64));
        }
        int t_cnt = 0;
        for (int j = 0; j < qn; j++) {
            int term = qterms[j];
            int64_t it = idf[term];
            if (it > 0) {
                int pend = post_off[term + 1];
                for (int p = post_off[term]; p < pend; p++) {
                    int doc_i = post_doc[p];
                    int64_t tf = post_tf[p];
                    int64_t sc = (it * tf * 2200LL) / (tf * 1000LL + (12LL * dl_norm[doc_i]) / 10LL);
                    if (stamp[doc_i] != q) {
                        stamp[doc_i] = q;
                        scores[doc_i] = sc;
                        touched[t_cnt++] = doc_i;
                    } else {
                        scores[doc_i] += sc;
                    }
                }
            }
        }
        int k_found = 0;
        for (int i = 0; i < t_cnt; i++) {
            int doc_i = touched[i];
            int64_t s = scores[doc_i];
            if (k_found < 10 || s > top_s[9] || (s == top_s[9] && doc_i < top_d[9])) {
                int pos = 9;
                if (k_found < 10) pos = k_found++;
                while (pos > 0 && (s > top_s[pos - 1] || (s == top_s[pos - 1] && doc_i < top_d[pos - 1]))) {
                    top_s[pos] = top_s[pos - 1];
                    top_d[pos] = top_d[pos - 1];
                    pos--;
                }
                top_s[pos] = s;
                top_d[pos] = doc_i;
            }
        }
        total_hits += k_found;
        for (int r = 0; r < k_found; r++) {
            ck = (ck * 31LL + static_cast<int64_t>(top_d[r]) * 10007LL + top_s[r]) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_hits), static_cast<long long>(ck));
    return 0;
}
