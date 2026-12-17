#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <vector>

struct AVL {
    std::vector<int64_t> keys;
    std::vector<int64_t> vals;
    std::vector<int> heights;
    std::vector<int> lefts;
    std::vector<int> rights;
    int root = -1;

    explicit AVL(int cap) {
        keys.reserve(cap);
        vals.reserve(cap);
        heights.reserve(cap);
        lefts.reserve(cap);
        rights.reserve(cap);
    }

    int h(int idx) const {
        return idx == -1 ? 0 : heights[idx];
    }

    void upd(int idx) {
        heights[idx] = 1 + std::max(h(lefts[idx]), h(rights[idx]));
    }

    int bf(int idx) const {
        return h(lefts[idx]) - h(rights[idx]);
    }

    int rot_r(int y) {
        int x = lefts[y];
        int t2 = rights[x];
        rights[x] = y;
        lefts[y] = t2;
        upd(y);
        upd(x);
        return x;
    }

    int rot_l(int x) {
        int y = rights[x];
        int t2 = lefts[y];
        lefts[y] = x;
        rights[x] = t2;
        upd(x);
        upd(y);
        return y;
    }

    int insert_node(int idx, int64_t key, int64_t val) {
        if (idx == -1) {
            int nid = static_cast<int>(keys.size());
            keys.push_back(key);
            vals.push_back(val);
            heights.push_back(1);
            lefts.push_back(-1);
            rights.push_back(-1);
            return nid;
        }
        if (key < keys[idx]) {
            lefts[idx] = insert_node(lefts[idx], key, val);
        } else if (key > keys[idx]) {
            rights[idx] = insert_node(rights[idx], key, val);
        } else {
            vals[idx] = val;
            return idx;
        }
        upd(idx);
        int b = bf(idx);
        if (b > 1 && key < keys[lefts[idx]]) {
            return rot_r(idx);
        }
        if (b < -1 && key > keys[rights[idx]]) {
            return rot_l(idx);
        }
        if (b > 1 && key > keys[lefts[idx]]) {
            lefts[idx] = rot_l(lefts[idx]);
            return rot_r(idx);
        }
        if (b < -1 && key < keys[rights[idx]]) {
            rights[idx] = rot_r(rights[idx]);
            return rot_l(idx);
        }
        return idx;
    }

    void insert(int64_t key, int64_t val) {
        root = insert_node(root, key, val);
    }

    int64_t search(int64_t key) const {
        int cur = root;
        while (cur != -1) {
            int64_t k = keys[cur];
            if (key == k) return vals[cur];
            cur = (key < k) ? lefts[cur] : rights[cur];
        }
        return 0;
    }
};

int main() {
    AVL t(100000);

    int64_t seed = 123456789;
    for (int i = 0; i < 80000; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        int64_t k = seed % 200000;
        int64_t v = (static_cast<int64_t>(i) * 3 + 7) & 0x7fffffff;
        t.insert(k, v);
    }

    int64_t checksum = 0;
    for (int i = 0; i < 300000; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        int64_t k = seed % 200000;
        int64_t val = t.search(k);
        checksum = (checksum * 31 + val) % 1000000007;
    }
    std::printf("%lld\n", static_cast<long long>(checksum));
    return 0;
}
