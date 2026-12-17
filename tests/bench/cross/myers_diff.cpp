#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {
constexpr int64_t MOD_V = 1000000007LL;
}

int main() {
    constexpr int max_d = 120;
    constexpr int stride = 241;
    constexpr int off = 120;

    std::vector<int> v(stride, 0);
    std::vector<int> trace((max_d + 1) * stride, 0);
    std::array<int64_t, 200> a{};
    std::array<int64_t, 300> b{};
    std::array<int64_t, 600> op_type{};
    std::array<int64_t, 600> op_val{};

    uint64_t rng = 20260501ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    int64_t total_edits = 0;
    int64_t ck = 0;

    for (int pair = 0; pair < 1200; pair++) {
        int n = 200;
        for (int i = 0; i < n; i++) {
            int64_t val = next_rng() & 63LL;
            a[i] = val;
            b[i] = val;
        }
        int m = n;
        int nmut = static_cast<int>(18LL + (next_rng() % 11LL));
        for (int mi = 0; mi < nmut; mi++) {
            int64_t kind = next_rng() % 3LL;
            if (kind == 0 && m > 120) {
                int pos = static_cast<int>(next_rng() % static_cast<int64_t>(m));
                for (int p = pos; p + 1 < m; p++) b[p] = b[p + 1];
                m--;
            } else if (kind == 1 && m < 260) {
                int pos = static_cast<int>(next_rng() % static_cast<int64_t>(m + 1));
                int64_t nv = next_rng() & 63LL;
                for (int p = m; p > pos; p--) b[p] = b[p - 1];
                b[pos] = nv;
                m++;
            } else {
                int pos = static_cast<int>(next_rng() % static_cast<int64_t>(m));
                b[pos] = next_rng() & 63LL;
            }
        }

        v[off + 1] = 0;
        int found_d = -1;
        for (int d = 0; d <= max_d; d++) {
            int tbase = d * stride;
            for (int k = -d; k <= d; k += 2) {
                int x;
                if (k == -d || (k != d && v[off + k - 1] < v[off + k + 1])) {
                    x = v[off + k + 1];
                } else {
                    x = v[off + k - 1] + 1;
                }
                int y = x - k;
                while (x < n && y < m && a[x] == b[y]) {
                    x++;
                    y++;
                }
                v[off + k] = x;
                trace[tbase + off + k] = x;
                if (x >= n && y >= m) {
                    found_d = d;
                    break;
                }
            }
            if (found_d >= 0) break;
        }

        int x = n;
        int y = m;
        int oc = 0;
        for (int bd = found_d; bd > 0; bd--) {
            int pbase = (bd - 1) * stride;
            int k = x - y;
            int prev_k;
            if (k == -bd || (k != bd && trace[pbase + off + k - 1] < trace[pbase + off + k + 1])) {
                prev_k = k + 1;
            } else {
                prev_k = k - 1;
            }
            int prev_x = trace[pbase + off + prev_k];
            int prev_y = prev_x - prev_k;
            while (x > prev_x && y > prev_y) {
                op_type[oc] = 0;
                op_val[oc] = a[x - 1];
                oc++;
                x--;
                y--;
            }
            if (x == prev_x) {
                op_type[oc] = 1;
                op_val[oc] = b[y - 1];
                oc++;
                y--;
            } else {
                op_type[oc] = 2;
                op_val[oc] = a[x - 1];
                oc++;
                x--;
            }
        }
        while (x > 0 && y > 0) {
            op_type[oc] = 0;
            op_val[oc] = a[x - 1];
            oc++;
            x--;
            y--;
        }

        total_edits += found_d;
        int64_t sh = found_d;
        for (int j = 0; j < oc; j++) {
            sh = (sh * 131LL + op_type[j] * 67LL + op_val[j]) % MOD_V;
        }
        ck = (ck * 31LL + sh) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_edits), static_cast<long long>(ck));
    return 0;
}
