#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int MAX_NODES = 131072;

struct Wheel {
    std::vector<int64_t> t_exp;
    std::vector<int64_t> t_per;
    std::vector<int> t_rep;
    std::vector<int64_t> t_pay;
    std::vector<int> t_st;
    std::vector<int> t_prev;
    std::vector<int> t_next;
    std::vector<int> t_bkt;
    std::array<int, 512> b_head{};
    std::array<int, 512> b_tail{};
    std::vector<int> free_stack;
    int free_top = MAX_NODES;

    Wheel()
        : t_exp(MAX_NODES, 0),
          t_per(MAX_NODES, 0),
          t_rep(MAX_NODES, 0),
          t_pay(MAX_NODES, 0),
          t_st(MAX_NODES, 0),
          t_prev(MAX_NODES, -1),
          t_next(MAX_NODES, -1),
          t_bkt(MAX_NODES, -1),
          free_stack(MAX_NODES) {
        for (int i = 0; i < MAX_NODES; i++) {
            free_stack[i] = MAX_NODES - 1 - i;
        }
        b_head.fill(-1);
        b_tail.fill(-1);
    }

    void bkt_push(int b, int u) {
        int tail = b_tail[b];
        t_prev[u] = tail;
        t_next[u] = -1;
        t_bkt[u] = b;
        if (tail != -1) t_next[tail] = u;
        else b_head[b] = u;
        b_tail[b] = u;
    }

    void bkt_remove(int u) {
        int b = t_bkt[u];
        int pr = t_prev[u];
        int nx = t_next[u];
        if (pr != -1) t_next[pr] = nx;
        else b_head[b] = nx;
        if (nx != -1) t_prev[nx] = pr;
        else b_tail[b] = pr;
        t_prev[u] = -1;
        t_next[u] = -1;
        t_bkt[u] = -1;
    }

    void schedule_node(int u, int64_t exp, int64_t now) {
        t_exp[u] = exp;
        t_st[u] = 1;
        if ((exp - now) < 256) {
            bkt_push(static_cast<int>(exp & 255LL), u);
        } else {
            bkt_push(256 + static_cast<int>((exp >> 8) & 255LL), u);
        }
    }
};

}  // namespace

int main() {
    constexpr int ring_h = 16384;
    Wheel w;
    uint64_t rng = 888777666ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    std::array<int, ring_h> handles{};
    handles.fill(-1);

    int h_wr = 0;
    int64_t fired = 0;
    int64_t canceled = 0;
    int64_t ck = 0;

    for (int64_t now = 0; now < 160000; now++) {
        for (int k = 0; k < 3; k++) {
            if (w.free_top > 0) {
                w.free_top--;
                int u = w.free_stack[w.free_top];
                int64_t delay;
                if ((next_rng() % 10LL) < 6LL) {
                    delay = 1LL + (next_rng() % 250LL);
                } else {
                    delay = 256LL + (next_rng() % 4096LL);
                }
                int64_t per = 0;
                int rep = 0;
                if ((next_rng() % 5LL) == 0) {
                    per = 17LL + (next_rng() % 200LL);
                    rep = 2;
                }
                int64_t pay = next_rng() % 100000LL;
                w.t_per[u] = per;
                w.t_rep[u] = rep;
                w.t_pay[u] = pay;
                w.schedule_node(u, now + delay, now);
                handles[h_wr] = u;
                h_wr = (h_wr + 1) & 16383;
            }
        }

        int ci = static_cast<int>(next_rng() & 16383LL);
        int cu = handles[ci];
        if (cu != -1 && w.t_st[cu] == 1) {
            w.bkt_remove(cu);
            w.t_st[cu] = 0;
            w.free_stack[w.free_top++] = cu;
            handles[ci] = -1;
            canceled++;
        }

        int64_t tick = now + 1;
        if ((tick & 255LL) == 0) {
            int cb = 256 + static_cast<int>((tick >> 8) & 255LL);
            int u = w.b_head[cb];
            w.b_head[cb] = -1;
            w.b_tail[cb] = -1;
            while (u != -1) {
                int nx = w.t_next[u];
                w.t_prev[u] = -1;
                w.t_next[u] = -1;
                w.t_bkt[u] = -1;
                w.bkt_push(static_cast<int>(w.t_exp[u] & 255LL), u);
                u = nx;
            }
        }

        int b0 = static_cast<int>(tick & 255LL);
        int u = w.b_head[b0];
        w.b_head[b0] = -1;
        w.b_tail[b0] = -1;
        while (u != -1) {
            int nx = w.t_next[u];
            w.t_prev[u] = -1;
            w.t_next[u] = -1;
            w.t_bkt[u] = -1;
            fired++;
            ck = (ck * 31LL + w.t_pay[u] * 7LL + tick) % MOD_V;
            if (w.t_rep[u] > 0) {
                w.t_rep[u]--;
                w.schedule_node(u, tick + w.t_per[u], tick);
            } else {
                w.t_st[u] = 0;
                w.free_stack[w.free_top++] = u;
            }
            u = nx;
        }
    }

    ck = (ck * 37LL + canceled) % MOD_V;
    std::printf("%lld\n%lld\n", static_cast<long long>(fired), static_cast<long long>(ck));
    return 0;
}
