#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

struct Treap {
    std::vector<int64_t> key;
    std::vector<int64_t> pri;
    std::vector<int64_t> left;
    std::vector<int64_t> right;
    int64_t free_head = -1;
    int64_t root = -1;
    int64_t size = 0;

    Treap() {
        key.reserve(32768);
        pri.reserve(32768);
        left.reserve(32768);
        right.reserve(32768);
    }

    int64_t alloc_node(int64_t k, int64_t p) {
        if (free_head != -1) {
            int64_t idx = free_head;
            free_head = left[idx];
            key[idx] = k;
            pri[idx] = p;
            left[idx] = -1;
            right[idx] = -1;
            return idx;
        }
        int64_t idx = static_cast<int64_t>(key.size());
        key.push_back(k);
        pri.push_back(p);
        left.push_back(-1);
        right.push_back(-1);
        return idx;
    }

    void free_node(int64_t idx) {
        left[idx] = free_head;
        right[idx] = -1;
        free_head = idx;
    }

    std::pair<int64_t, int64_t> split(int64_t u, int64_t k) {
        if (u == -1) {
            return {-1, -1};
        }
        if (key[u] < k) {
            auto [l, r] = split(right[u], k);
            right[u] = l;
            return {u, r};
        }
        auto [l, r] = split(left[u], k);
        left[u] = r;
        return {l, u};
    }

    int64_t merge(int64_t a, int64_t b) {
        if (a == -1) return b;
        if (b == -1) return a;
        if (pri[a] > pri[b]) {
            right[a] = merge(right[a], b);
            return a;
        }
        left[b] = merge(a, left[b]);
        return b;
    }

    bool contains(int64_t k) const {
        int64_t u = root;
        while (u != -1) {
            int64_t ku = key[u];
            if (k == ku) return true;
            u = (k < ku) ? left[u] : right[u];
        }
        return false;
    }

    void insert(int64_t k, int64_t p) {
        if (contains(k)) return;
        auto [l, r] = split(root, k);
        int64_t n = alloc_node(k, p);
        root = merge(merge(l, n), r);
        size += 1;
    }

    void erase(int64_t k) {
        auto [l1, r1] = split(root, k);
        auto [l2, r2] = split(r1, k + 1);
        if (l2 != -1) {
            free_node(l2);
            size -= 1;
        }
        root = merge(l1, r2);
    }
};

int main() {
    Treap tr;
    int64_t rng = 123456789;
    int64_t hits = 0;
    int64_t ck = 0;
    for (int64_t step = 0; step < 120000; step++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t op = rng % 10;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t k = rng % 40000;
        if (op < 4) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            tr.insert(k, rng);
        } else if (op < 6) {
            tr.erase(k);
        } else {
            if (tr.contains(k)) {
                hits += 1;
                ck = (ck * 131 + k + 1) % 1000000007;
            }
        }
    }
    std::printf("%lld\n%lld\n%lld\n",
                static_cast<long long>(hits),
                static_cast<long long>(ck),
                static_cast<long long>(tr.size));
    return 0;
}
