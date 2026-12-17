#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

bool less_rec(int64_t k1, int64_t s1, int64_t k2, int64_t s2) {
    if (k1 != k2) return k1 < k2;
    return s1 > s2;
}

void swap_run(std::vector<int64_t>& rk, std::vector<int64_t>& rs,
              std::vector<int64_t>& rv, std::vector<int64_t>& rt, int a, int b) {
    std::swap(rk[a], rk[b]);
    std::swap(rs[a], rs[b]);
    std::swap(rv[a], rv[b]);
    std::swap(rt[a], rt[b]);
}

void sift_max_run(std::vector<int64_t>& rk, std::vector<int64_t>& rs,
                  std::vector<int64_t>& rv, std::vector<int64_t>& rt, int start, int n) {
    int i = start;
    while (true) {
        int l = i * 2 + 1;
        if (l >= n) break;
        int best = l;
        int r = l + 1;
        if (r < n && less_rec(rk[best], rs[best], rk[r], rs[r])) {
            best = r;
        }
        if (less_rec(rk[i], rs[i], rk[best], rs[best])) {
            swap_run(rk, rs, rv, rt, i, best);
            i = best;
        } else {
            break;
        }
    }
}

void heapsort_run(std::vector<int64_t>& rk, std::vector<int64_t>& rs,
                  std::vector<int64_t>& rv, std::vector<int64_t>& rt, int n) {
    for (int start = n / 2 - 1; start >= 0; start--) {
        sift_max_run(rk, rs, rv, rt, start, n);
    }
    for (int end = n - 1; end > 0; end--) {
        swap_run(rk, rs, rv, rt, 0, end);
        sift_max_run(rk, rs, rv, rt, 0, end);
    }
}

bool heap_less(const int64_t* all_k, const int64_t* all_s, const int* run_pos, int ra, int rb) {
    int pa = run_pos[ra];
    int pb = run_pos[rb];
    return less_rec(all_k[pa], all_s[pa], all_k[pb], all_s[pb]);
}

void sift_min_merge(std::array<int, 9>& heap, int hsz, const int64_t* all_k,
                    const int64_t* all_s, const int* run_pos) {
    int i = 0;
    while (true) {
        int l = i * 2 + 1;
        if (l >= hsz) break;
        int best = l;
        int rr = l + 1;
        if (rr < hsz && heap_less(all_k, all_s, run_pos, heap[rr], heap[best])) {
            best = rr;
        }
        if (heap_less(all_k, all_s, run_pos, heap[best], heap[i])) {
            std::swap(heap[i], heap[best]);
            i = best;
        } else {
            break;
        }
    }
}

}  // namespace

int main() {
    uint64_t rng = 555123456ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    int64_t global_seq = 1;
    std::vector<int64_t> l1_k(40000);
    std::vector<int64_t> l1_v(40000);
    int n_l1 = 0;
    int64_t hits = 0;
    int64_t ck = 0;

    std::vector<int64_t> rk(12000);
    std::vector<int64_t> rs(12000);
    std::vector<int64_t> rv(12000);
    std::vector<int64_t> rt(12000);

    constexpr int max_all = 140000;
    std::vector<int64_t> all_k(max_all);
    std::vector<int64_t> all_s(max_all);
    std::vector<int64_t> all_v(max_all);
    std::vector<int64_t> all_t(max_all);
    std::vector<int64_t> new_k(40000);
    std::vector<int64_t> new_v(40000);

    for (int cyc = 0; cyc < 4; cyc++) {
        int all_len = 0;
        std::array<int, 9> run_pos{};
        std::array<int, 9> run_end{};
        int nruns = 0;

        for (int rn = 0; rn < 8; rn++) {
            for (int j = 0; j < 12000; j++) {
                int64_t k = next_rng() % 40000LL;
                int64_t tomb = ((next_rng() % 10LL) == 0) ? 1 : 0;
                int64_t val = 0;
                if (tomb == 0) {
                    val = 1 + (next_rng() % 100000LL);
                }
                rk[j] = k;
                rs[j] = global_seq;
                rv[j] = val;
                rt[j] = tomb;
                global_seq++;
            }
            heapsort_run(rk, rs, rv, rt, 12000);
            int st = all_len;
            int64_t prev_k = -1;
            for (int j = 0; j < 12000; j++) {
                if (rk[j] != prev_k) {
                    all_k[all_len] = rk[j];
                    all_s[all_len] = rs[j];
                    all_v[all_len] = rv[j];
                    all_t[all_len] = rt[j];
                    all_len++;
                    prev_k = rk[j];
                }
            }
            run_pos[nruns] = st;
            run_end[nruns] = all_len;
            nruns++;
        }

        if (n_l1 > 0) {
            int st = all_len;
            for (int j = 0; j < n_l1; j++) {
                all_k[all_len] = l1_k[j];
                all_s[all_len] = 0;
                all_v[all_len] = l1_v[j];
                all_t[all_len] = 0;
                all_len++;
            }
            run_pos[nruns] = st;
            run_end[nruns] = all_len;
            nruns++;
        }

        std::array<int, 9> heap{};
        int hsz = 0;
        for (int r = 0; r < nruns; r++) {
            if (run_pos[r] < run_end[r]) {
                heap[hsz] = r;
                int hi = hsz;
                hsz++;
                while (hi > 0) {
                    int p = (hi - 1) >> 1;
                    if (heap_less(all_k.data(), all_s.data(), run_pos.data(), heap[hi], heap[p])) {
                        std::swap(heap[hi], heap[p]);
                        hi = p;
                    } else {
                        break;
                    }
                }
            }
        }

        int new_len = 0;
        int64_t last_k = -1;
        while (hsz > 0) {
            int top_r = heap[0];
            int pos = run_pos[top_r];
            int64_t k = all_k[pos];
            int64_t v = all_v[pos];
            int64_t t = all_t[pos];
            run_pos[top_r] = pos + 1;
            if (run_pos[top_r] < run_end[top_r]) {
                sift_min_merge(heap, hsz, all_k.data(), all_s.data(), run_pos.data());
            } else {
                hsz--;
                if (hsz > 0) {
                    heap[0] = heap[hsz];
                    sift_min_merge(heap, hsz, all_k.data(), all_s.data(), run_pos.data());
                }
            }
            if (k != last_k) {
                last_k = k;
                if (t == 0) {
                    new_k[new_len] = k;
                    new_v[new_len] = v;
                    new_len++;
                }
            }
        }

        std::swap(l1_k, new_k);
        std::swap(l1_v, new_v);
        n_l1 = new_len;
        ck = (ck * 37LL + static_cast<int64_t>(n_l1)) % MOD_V;

        for (int q = 0; q < 60000; q++) {
            int64_t qk = next_rng() % 40000LL;
            int lo = 0;
            int hi = n_l1;
            while (lo < hi) {
                int mid = (lo + hi) >> 1;
                if (l1_k[mid] < qk) lo = mid + 1;
                else hi = mid;
            }
            if (lo < n_l1 && l1_k[lo] == qk) {
                hits++;
                ck = (ck * 31LL + l1_v[lo]) % MOD_V;
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(hits), static_cast<long long>(ck));
    return 0;
}
