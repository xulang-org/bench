#include <array>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

int64_t mix32(uint64_t x) {
    constexpr uint64_t mask = 4294967295ULL;
    constexpr uint64_t mul = 73244475ULL;
    uint64_t h = x & mask;
    h = h ^ (h >> 16);
    h = (h * mul) & mask;
    h = h ^ (h >> 16);
    h = (h * mul) & mask;
    h = h ^ (h >> 16);
    return static_cast<int64_t>(h);
}

void sift_max_ring(std::vector<int64_t>& rt, std::vector<int64_t>& rn, int start, int n) {
    int i = start;
    while (true) {
        int l = i * 2 + 1;
        if (l >= n) break;
        int best = l;
        int r = l + 1;
        if (r < n && rt[r] > rt[best]) best = r;
        if (rt[i] < rt[best]) {
            std::swap(rt[i], rt[best]);
            std::swap(rn[i], rn[best]);
            i = best;
        } else {
            break;
        }
    }
}

void heapsort_ring(std::vector<int64_t>& rt, std::vector<int64_t>& rn, int n) {
    for (int start = n / 2 - 1; start >= 0; start--) {
        sift_max_ring(rt, rn, start, n);
    }
    for (int end = n - 1; end > 0; end--) {
        std::swap(rt[0], rt[end]);
        std::swap(rn[0], rn[end]);
        sift_max_ring(rt, rn, 0, end);
    }
}

int build_ring(const std::array<int64_t, 48>& alive, std::vector<int64_t>& ring_tok,
               std::vector<int64_t>& ring_node) {
    constexpr int max_nodes = 48;
    constexpr int vnodes = 128;
    constexpr uint64_t gold_c = 2654435769ULL;
    int sz = 0;
    for (int nid = 0; nid < max_nodes; nid++) {
        if (alive[nid] == 1) {
            for (int v = 0; v < vnodes; v++) {
                uint64_t raw = ((static_cast<uint64_t>(nid) << 10) | static_cast<uint64_t>(v)) ^ gold_c;
                ring_tok[sz] = mix32(raw);
                ring_node[sz] = nid;
                sz++;
            }
        }
    }
    heapsort_ring(ring_tok, ring_node, sz);
    return sz;
}

int64_t route_tok(const std::vector<int64_t>& ring_tok, const std::vector<int64_t>& ring_node,
                  int64_t tok, int sz) {
    int lo = 0;
    int hi = sz;
    while (lo < hi) {
        int mid = (lo + hi) >> 1;
        if (ring_tok[mid] < tok) lo = mid + 1;
        else hi = mid;
    }
    if (lo == sz) lo = 0;
    return ring_node[lo];
}

}  // namespace

int main() {
    constexpr uint64_t mask32 = 4294967295ULL;
    constexpr int max_nodes = 48;
    constexpr int vnodes = 128;
    constexpr int n_keys = 150000;

    std::array<int64_t, 48> alive{};
    std::array<int64_t, 48> node_load{};
    for (int nid = 0; nid < max_nodes; nid++) {
        alive[nid] = (nid < 32) ? 1 : 0;
    }

    std::vector<int64_t> ring_tok(max_nodes * vnodes);
    std::vector<int64_t> ring_node(max_nodes * vnodes);
    std::vector<int64_t> key_tok(n_keys);
    std::vector<int64_t> prev_owner(n_keys);

    for (int i = 0; i < n_keys; i++) {
        key_tok[i] = mix32((static_cast<uint64_t>(i) * 2654435761ULL + 12345ULL) & mask32);
    }

    int ring_sz = build_ring(alive, ring_tok, ring_node);
    int64_t ck = 0;
    for (int p = 0; p < 4; p++) {
        uint64_t salt = static_cast<uint64_t>(p) * 7919ULL;
        for (int i = 0; i < n_keys; i++) {
            int64_t t = mix32((static_cast<uint64_t>(key_tok[i]) + salt) & mask32);
            int64_t owner = route_tok(ring_tok, ring_node, t, ring_sz);
            node_load[owner]++;
            ck = (ck * 31LL + owner + 1LL) % MOD_V;
        }
    }

    for (int i = 0; i < n_keys; i++) {
        prev_owner[i] = route_tok(ring_tok, ring_node, key_tok[i], ring_sz);
    }

    int64_t total_moved = 0;
    for (int step = 0; step < 4; step++) {
        if (step == 0) {
            alive[32] = 1; alive[33] = 1; alive[34] = 1; alive[35] = 1;
        } else if (step == 1) {
            alive[5] = 0; alive[19] = 0;
        } else if (step == 2) {
            alive[36] = 1; alive[37] = 1; alive[38] = 1; alive[39] = 1; alive[40] = 1; alive[41] = 1;
        } else {
            alive[2] = 0; alive[11] = 0; alive[24] = 0; alive[33] = 0;
        }
        ring_sz = build_ring(alive, ring_tok, ring_node);
        int64_t moved = 0;
        for (int i = 0; i < n_keys; i++) {
            int64_t o = route_tok(ring_tok, ring_node, key_tok[i], ring_sz);
            if (o != prev_owner[i]) {
                moved++;
                prev_owner[i] = o;
            }
            ck = (ck * 31LL + o + 1LL) % MOD_V;
        }
        total_moved += moved;
        ck = (ck * 37LL + moved) % MOD_V;
    }

    for (int nid = 0; nid < max_nodes; nid++) {
        ck = (ck * 31LL + node_load[nid]) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_moved), static_cast<long long>(ck));
    return 0;
}
