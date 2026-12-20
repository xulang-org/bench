#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

static inline int64_t lcg(int64_t seed) {
    return (seed * 1103515245 + 12345) & 2147483647;
}

int main() {
    constexpr int n = 200000;
    constexpr int q = 200000;
    std::vector<int64_t> st(n);
    std::vector<int64_t> en(n);
    std::vector<int64_t> max_en(n, 0);
    std::vector<int64_t> qst(q);
    std::vector<int64_t> qen(q);

    int64_t seed = 123456789;
    int64_t cur_st = 0;
    for (int i = 0; i < n; i++) {
        seed = lcg(seed);
        cur_st += seed % 100;
        seed = lcg(seed);
        int64_t ln = 1 + (seed % 5000);
        st[i] = cur_st;
        en[i] = cur_st + ln;
    }
    int64_t max_coord = cur_st + 1;

    for (int i = 0; i < q; i++) {
        seed = lcg(seed);
        int64_t qs = seed % max_coord;
        seed = lcg(seed);
        int64_t ln = 1 + (seed % 5000);
        qst[i] = qs;
        qen[i] = qs + ln;
    }

    for (int i = 0; i < n; i += 2) {
        max_en[i] = en[i];
    }
    int k = 1;
    while ((1 << k) <= n) {
        int x = 1 << (k - 1);
        int i0 = (x << 1) - 1;
        int step = x << 2;
        for (int i = i0; i < n; i += step) {
            int64_t el = max_en[i - x];
            int64_t er;
            if (i + x < n) {
                er = max_en[i + x];
            } else {
                er = en[i];
                int lim = std::min(i + (x << 1), n);
                for (int j = i + 1; j < lim; j++) {
                    if (en[j] > er) er = en[j];
                }
            }
            max_en[i] = std::max({en[i], el, er});
        }
        k++;
    }
    int max_k = k - 1;

    std::array<int, 64> sk{}, sx{}, sw{};
    int64_t hits = 0;
    int64_t cov_sum = 0;
    int root_x = (1 << max_k) - 1;

    for (int qi = 0; qi < q; qi++) {
        int64_t qs = qst[qi];
        int64_t qe = qen[qi];
        sk[0] = max_k;
        sx[0] = root_x;
        sw[0] = 0;
        int sp = 1;
        while (sp > 0) {
            sp--;
            int kk = sk[sp];
            int x = sx[sp];
            int w = sw[sp];
            if (kk <= 3) {
                int i0 = (x >> kk) << kk;
                int i1 = std::min(i0 + (1 << (kk + 1)) - 1, n);
                for (int ii = i0; ii < i1 && st[ii] < qe; ii++) {
                    if (qs < en[ii]) {
                        hits++;
                        int64_t os = std::max(qs, st[ii]);
                        int64_t oe = std::min(qe, en[ii]);
                        cov_sum += oe - os;
                    }
                }
            } else if (w == 0) {
                int y = x - (1 << (kk - 1));
                sk[sp] = kk;
                sx[sp] = x;
                sw[sp] = 1;
                sp++;
                if (y >= n || max_en[y] > qs) {
                    sk[sp] = kk - 1;
                    sx[sp] = y;
                    sw[sp] = 0;
                    sp++;
                }
            } else if (x < n && st[x] < qe) {
                if (qs < en[x]) {
                    hits++;
                    int64_t os = std::max(qs, st[x]);
                    int64_t oe = std::min(qe, en[x]);
                    cov_sum += oe - os;
                }
                sk[sp] = kk - 1;
                sx[sp] = x + (1 << (kk - 1));
                sw[sp] = 0;
                sp++;
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(hits), static_cast<long long>(cov_sum));
    return 0;
}
