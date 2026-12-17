#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

struct BPlusTree {
    std::vector<int64_t> is_leaf;
    std::vector<int64_t> nkeys;
    std::vector<int64_t> next_leaf;
    std::vector<int64_t> keys;
    std::vector<int64_t> vals;
    std::vector<int64_t> children;
    int len = 0;
    int cap = 256;
    std::array<int, 16> path_node{};
    std::array<int, 16> path_idx{};
    int root = 0;

    BPlusTree() {
        is_leaf.resize(cap);
        nkeys.resize(cap);
        next_leaf.resize(cap);
        keys.resize(static_cast<size_t>(cap) * 32);
        vals.resize(static_cast<size_t>(cap) * 32);
        children.resize(static_cast<size_t>(cap) * 33);
        root = alloc_node(1);
    }

    void ensure_node_cap() {
        if (len < cap) return;
        int ncap = cap * 2;
        is_leaf.resize(ncap);
        nkeys.resize(ncap);
        next_leaf.resize(ncap);
        keys.resize(static_cast<size_t>(ncap) * 32);
        vals.resize(static_cast<size_t>(ncap) * 32);
        children.resize(static_cast<size_t>(ncap) * 33);
        cap = ncap;
    }

    int alloc_node(int64_t leaf) {
        ensure_node_cap();
        int u = len++;
        is_leaf[u] = leaf;
        nkeys[u] = 0;
        next_leaf[u] = -1;
        int base = u * 32;
        int cbase = u * 33;
        for (int j = 0; j < 32; j++) {
            keys[base + j] = 0;
            vals[base + j] = 0;
        }
        for (int c = 0; c < 33; c++) {
            children[cbase + c] = -1;
        }
        return u;
    }

    int descend_leaf(int64_t k) const {
        int u = root;
        while (is_leaf[u] == 0) {
            int base = u * 32;
            int lo = 0;
            int hi = static_cast<int>(nkeys[u]);
            while (lo < hi) {
                int mid = (lo + hi) >> 1;
                if (keys[base + mid] <= k) lo = mid + 1;
                else hi = mid;
            }
            u = static_cast<int>(children[u * 33 + lo]);
        }
        return u;
    }

    void insert(int64_t k, int64_t v) {
        int u = root;
        int depth = 0;
        while (is_leaf[u] == 0) {
            int base = u * 32;
            int lo = 0;
            int hi = static_cast<int>(nkeys[u]);
            while (lo < hi) {
                int mid = (lo + hi) >> 1;
                if (keys[base + mid] <= k) lo = mid + 1;
                else hi = mid;
            }
            path_node[depth] = u;
            path_idx[depth] = lo;
            depth++;
            u = static_cast<int>(children[u * 33 + lo]);
        }

        int base = u * 32;
        int n = static_cast<int>(nkeys[u]);
        int lo = 0;
        int hi = n;
        while (lo < hi) {
            int mid = (lo + hi) >> 1;
            if (keys[base + mid] < k) lo = mid + 1;
            else hi = mid;
        }
        if (lo < n && keys[base + lo] == k) {
            vals[base + lo] = v;
            return;
        }
        for (int j = n; j > lo; j--) {
            keys[base + j] = keys[base + j - 1];
            vals[base + j] = vals[base + j - 1];
        }
        keys[base + lo] = k;
        vals[base + lo] = v;
        n++;
        nkeys[u] = n;
        if (n < 32) return;

        int r = alloc_node(1);
        base = u * 32;
        int rbase = r * 32;
        for (int j = 0; j < 16; j++) {
            keys[rbase + j] = keys[base + 16 + j];
            vals[rbase + j] = vals[base + 16 + j];
        }
        nkeys[u] = 16;
        nkeys[r] = 16;
        next_leaf[r] = next_leaf[u];
        next_leaf[u] = r;
        int64_t up_key = keys[rbase];
        int64_t up_right = r;

        for (int d = depth - 1; d >= 0; d--) {
            int p = path_node[d];
            int ins = path_idx[d];
            int pbase = p * 32;
            int pcbase = p * 33;
            int pn = static_cast<int>(nkeys[p]);
            for (int k_idx = pn; k_idx > ins; k_idx--) {
                keys[pbase + k_idx] = keys[pbase + k_idx - 1];
                children[pcbase + k_idx + 1] = children[pcbase + k_idx];
            }
            keys[pbase + ins] = up_key;
            children[pcbase + ins + 1] = up_right;
            pn++;
            nkeys[p] = pn;
            if (pn < 32) return;

            int nr = alloc_node(0);
            pbase = p * 32;
            pcbase = p * 33;
            int nrbase = nr * 32;
            int nrcbase = nr * 33;
            int64_t mid_key = keys[pbase + 16];
            for (int m = 0; m < 15; m++) {
                keys[nrbase + m] = keys[pbase + 17 + m];
            }
            for (int c = 0; c < 16; c++) {
                children[nrcbase + c] = children[pcbase + 17 + c];
            }
            nkeys[p] = 16;
            nkeys[nr] = 15;
            up_key = mid_key;
            up_right = nr;
        }

        int new_root = alloc_node(0);
        keys[new_root * 32] = up_key;
        children[new_root * 33] = root;
        children[new_root * 33 + 1] = up_right;
        nkeys[new_root] = 1;
        root = new_root;
    }

    int64_t lookup(int64_t k) const {
        int u = descend_leaf(k);
        int base = u * 32;
        int n = static_cast<int>(nkeys[u]);
        int lo = 0;
        int hi = n;
        while (lo < hi) {
            int mid = (lo + hi) >> 1;
            if (keys[base + mid] < k) lo = mid + 1;
            else hi = mid;
        }
        if (lo < n && keys[base + lo] == k) return vals[base + lo];
        return -1;
    }
};

}  // namespace

int main() {
    BPlusTree t;
    uint64_t rng = 123456789ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    for (int64_t i = 0; i < 80000; i++) {
        int64_t k = next_rng() % 1000000LL;
        int64_t v = (i * 17LL + (next_rng() & 1023LL)) % 1000000LL;
        t.insert(k, v);
    }

    int64_t hits = 0;
    int64_t ck = 0;
    for (int q = 0; q < 120000; q++) {
        int64_t k = next_rng() % 1000000LL;
        int64_t v = t.lookup(k);
        if (v >= 0) {
            hits++;
            ck = (ck * 31LL + v) % MOD_V;
        }
    }

    int64_t rcnt = 0;
    for (int r = 0; r < 2000; r++) {
        int64_t lo_k = next_rng() % 999000LL;
        int64_t hi_k = lo_k + 1000LL;
        int u = t.descend_leaf(lo_k);
        int base0 = u * 32;
        int n0 = static_cast<int>(t.nkeys[u]);
        int lo = 0;
        int hi = n0;
        while (lo < hi) {
            int mid = (lo + hi) >> 1;
            if (t.keys[base0 + mid] < lo_k) lo = mid + 1;
            else hi = mid;
        }
        int64_t cnt = 0;
        int64_t s = 0;
        int idx = lo;
        while (u != -1) {
            int base = u * 32;
            int n = static_cast<int>(t.nkeys[u]);
            bool done = false;
            for (int j = idx; j < n; j++) {
                if (t.keys[base + j] > hi_k) {
                    done = true;
                    break;
                }
                cnt++;
                s = (s + t.vals[base + j]) % MOD_V;
            }
            if (done) break;
            u = static_cast<int>(t.next_leaf[u]);
            idx = 0;
        }
        rcnt += cnt;
        ck = (ck * 37LL + s + cnt) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(hits + rcnt), static_cast<long long>(ck));
    return 0;
}
