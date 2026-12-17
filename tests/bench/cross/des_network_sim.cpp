#include <array>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_PKTS = 65000;
constexpr size_t MAX_EV = 65536;

struct EventHeap {
    std::vector<int64_t> ev_t;
    std::vector<int64_t> ev_id;
    std::vector<int> ev_node;
    std::vector<int> ev_dst;
    std::vector<int> ev_hops;
    size_t hsz = 0;

    explicit EventHeap(size_t cap)
        : ev_t(cap), ev_id(cap), ev_node(cap), ev_dst(cap), ev_hops(cap) {}

    inline bool less(size_t i, size_t j) const {
        if (ev_t[i] != ev_t[j]) return ev_t[i] < ev_t[j];
        return ev_id[i] < ev_id[j];
    }

    inline void swap_elems(size_t i, size_t j) {
        std::swap(ev_t[i], ev_t[j]);
        std::swap(ev_id[i], ev_id[j]);
        std::swap(ev_node[i], ev_node[j]);
        std::swap(ev_dst[i], ev_dst[j]);
        std::swap(ev_hops[i], ev_hops[j]);
    }

    inline void push(int64_t t, int64_t id, int nd, int dst, int hops) {
        size_t idx = hsz++;
        ev_t[idx] = t;
        ev_id[idx] = id;
        ev_node[idx] = nd;
        ev_dst[idx] = dst;
        ev_hops[idx] = hops;
        while (idx > 0) {
            size_t par = (idx - 1) / 2;
            if (!less(idx, par)) break;
            swap_elems(par, idx);
            idx = par;
        }
    }

    inline void pop_min(int64_t& t, int64_t& id, int& nd, int& dst, int& hops) {
        t = ev_t[0];
        id = ev_id[0];
        nd = ev_node[0];
        dst = ev_dst[0];
        hops = ev_hops[0];
        --hsz;
        if (hsz > 0) {
            ev_t[0] = ev_t[hsz];
            ev_id[0] = ev_id[hsz];
            ev_node[0] = ev_node[hsz];
            ev_dst[0] = ev_dst[hsz];
            ev_hops[0] = ev_hops[hsz];
            size_t p = 0;
            for (;;) {
                size_t lch = p * 2 + 1;
                if (lch >= hsz) break;
                size_t sm = lch;
                size_t rch = lch + 1;
                if (rch < hsz && less(rch, lch)) sm = rch;
                if (!less(sm, p)) break;
                swap_elems(p, sm);
                p = sm;
            }
        }
    }
};

}  // namespace

int main() {
    std::array<int64_t, 128> link_free{};
    EventHeap heap(MAX_EV);

    int64_t rng = 123987456;
    for (int i = 0; i < 32; ++i) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int dst = (i + 5 + static_cast<int>(rng % 27)) & 31;
        heap.push(static_cast<int64_t>(i * 7) + (rng & 15), i, i, dst, 0);
    }

    int next_pid = 32;
    int64_t delivered = 0;
    int64_t total_hops = 0;
    int64_t ck = 0;

    while (heap.hsz > 0) {
        int64_t now = 0;
        int64_t id = 0;
        int cur = 0;
        int dst = 0;
        int hops = 0;
        heap.pop_min(now, id, cur, dst, hops);

        if (hops == 0 && next_pid < N_PKTS) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int ndst = (cur + 3 + static_cast<int>(rng % 29)) & 31;
            int64_t dt = 8 + ((rng >> 8) & 15);
            heap.push(now + dt, next_pid++, cur, ndst, 0);
        }

        if (cur == dst) {
            ++delivered;
            total_hops += hops;
            ck = (ck * 31 + id + static_cast<int64_t>(hops) * 17 + (now & 4095)) % MOD_V;
        } else {
            int cr = cur >> 3;
            int cc = cur & 7;
            int dr = dst >> 3;
            int dc = dst & 7;
            int dir = 0;
            int nxt = 0;
            if (cc < dc) {
                dir = 3;
                nxt = cur + 1;
            } else if (cc > dc) {
                dir = 2;
                nxt = cur - 1;
            } else if (cr < dr) {
                dir = 1;
                nxt = cur + 8;
            } else {
                dir = 0;
                nxt = cur - 8;
            }
            size_t lidx = static_cast<size_t>(cur * 4 + dir);
            int64_t tx_start = (link_free[lidx] > now) ? link_free[lidx] : now;
            int64_t tx_done = tx_start + 3 + (id & 3);
            link_free[lidx] = tx_done;
            heap.push(tx_done + 5, id, nxt, dst, hops + 1);
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(delivered),
                static_cast<long long>((ck * 13 + total_hops) % MOD_V));
    return 0;
}
