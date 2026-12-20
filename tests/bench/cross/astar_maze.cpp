#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

struct MinHeap {
    std::vector<int64_t> f;
    std::vector<int64_t> n;

    MinHeap() {
        f.reserve(32768);
        n.reserve(32768);
    }

    void clear() {
        f.clear();
        n.clear();
    }

    bool empty() const {
        return n.empty();
    }

    void push(int64_t fval, int64_t node) {
        int64_t i = static_cast<int64_t>(n.size());
        f.push_back(fval);
        n.push_back(node);
        while (i > 0) {
            int64_t p = (i - 1) / 2;
            if (f[p] > f[i] || (f[p] == f[i] && n[p] > n[i])) {
                std::swap(f[p], f[i]);
                std::swap(n[p], n[i]);
                i = p;
            } else {
                break;
            }
        }
    }

    int64_t pop() {
        int64_t top = n[0];
        f[0] = f.back();
        n[0] = n.back();
        f.pop_back();
        n.pop_back();
        int64_t sz = static_cast<int64_t>(n.size());
        if (sz > 0) {
            int64_t i = 0;
            while (true) {
                int64_t l = 2 * i + 1;
                if (l >= sz) break;
                int64_t r = l + 1;
                int64_t best = l;
                if (r < sz && (f[r] < f[l] || (f[r] == f[l] && n[r] < n[l]))) {
                    best = r;
                }
                if (f[best] < f[i] || (f[best] == f[i] && n[best] < n[i])) {
                    std::swap(f[i], f[best]);
                    std::swap(n[i], n[best]);
                    i = best;
                } else {
                    break;
                }
            }
        }
        return top;
    }
};

int main() {
    constexpr int64_t W = 81;
    constexpr int64_t H = 81;
    constexpr int64_t N = 6561;
    constexpr int64_t INF = 1000000000;
    constexpr int64_t start = 82;
    constexpr int64_t goal = 79 * 81 + 79;
    constexpr int64_t gx = 79;
    constexpr int64_t gy = 79;

    std::vector<int64_t> grid(N);
    std::vector<int64_t> g_score(N);
    std::vector<int64_t> closed(N);
    std::vector<int64_t> stk_x(N);
    std::vector<int64_t> stk_y(N);
    MinHeap h;

    constexpr std::array<int64_t, 4> dx = {0, 0, -2, 2};
    constexpr std::array<int64_t, 4> dy = {-2, 2, 0, 0};
    std::array<int64_t, 4> dirs{};

    int64_t sum_d = 0;
    int64_t poly_d = 0;
    for (int64_t m = 0; m < 60; m++) {
        int64_t rng = 100003 + m * 9973;
        for (int64_t i = 0; i < N; i++) {
            grid[i] = 1;
            g_score[i] = INF;
            closed[i] = 0;
        }
        grid[start] = 0;
        int64_t sp = 1;
        stk_x[0] = 1;
        stk_y[0] = 1;
        while (sp > 0) {
            int64_t cx = stk_x[sp - 1];
            int64_t cy = stk_y[sp - 1];
            int64_t dc = 0;
            for (int64_t d = 0; d < 4; d++) {
                int64_t nx = cx + dx[d];
                int64_t ny = cy + dy[d];
                if (nx >= 1 && nx <= W - 2 && ny >= 1 && ny <= H - 2 && grid[ny * W + nx] == 1) {
                    dirs[dc++] = d;
                }
            }
            if (dc == 0) {
                sp -= 1;
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                int64_t pick = dirs[rng % dc];
                int64_t nx = cx + dx[pick];
                int64_t ny = cy + dy[pick];
                int64_t mx = (cx + nx) / 2;
                int64_t my = (cy + ny) / 2;
                grid[my * W + mx] = 0;
                grid[ny * W + nx] = 0;
                stk_x[sp] = nx;
                stk_y[sp] = ny;
                sp += 1;
            }
        }

        for (int64_t y = 1; y < H - 1; y++) {
            for (int64_t x = 1; x < W - 1; x++) {
                int64_t idx = y * W + x;
                if (grid[idx] == 1) {
                    if ((grid[idx - 1] == 0 && grid[idx + 1] == 0) || (grid[idx - W] == 0 && grid[idx + W] == 0)) {
                        rng = (rng * 1103515245 + 12345) & 2147483647;
                        if ((rng % 100) < 12) {
                            grid[idx] = 0;
                        }
                    }
                }
            }
        }

        g_score[start] = 0;
        h.clear();
        h.push(156, start);
        int64_t ans = -1;
        while (!h.empty()) {
            int64_t u = h.pop();
            if (closed[u] != 0) continue;
            closed[u] = 1;
            if (u == goal) {
                ans = g_score[u];
                break;
            }
            int64_t gu = g_score[u] + 1;
            int64_t ux = u % W;
            int64_t uy = u / W;

            auto try_relax = [&](int64_t v, int64_t vx, int64_t vy) {
                if (grid[v] == 0 && closed[v] == 0 && gu < g_score[v]) {
                    g_score[v] = gu;
                    int64_t dhx = std::abs(gx - vx);
                    int64_t dhy = std::abs(gy - vy);
                    h.push(gu + dhx + dhy, v);
                }
            };

            if (uy > 0) try_relax(u - W, ux, uy - 1);
            if (uy + 1 < H) try_relax(u + W, ux, uy + 1);
            if (ux > 0) try_relax(u - 1, ux - 1, uy);
            if (ux + 1 < W) try_relax(u + 1, ux + 1, uy);
        }
        sum_d += ans;
        poly_d = (poly_d * 1000003 + ans) % 1000000007;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(sum_d), static_cast<long long>(poly_d));
    return 0;
}
