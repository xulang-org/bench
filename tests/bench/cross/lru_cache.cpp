#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

struct Node {
    int64_t key = -1;
    int64_t val = 0;
    int32_t prev = -1;
    int32_t next = -1;
};

class LRU {
public:
    LRU(int32_t cap, int32_t table_size)
        : nodes_(static_cast<size_t>(cap)),
          table_(static_cast<size_t>(table_size), -1),
          cap_(cap) {}

    int64_t put(int64_t key, int64_t val) {
        const int32_t old_idx = table_[static_cast<size_t>(key)];
        if (old_idx >= 0) {
            nodes_[static_cast<size_t>(old_idx)].val = val;
            remove(old_idx);
            push_front(old_idx);
            return val;
        }
        int32_t idx = -1;
        if (count_ < cap_) {
            idx = count_++;
        } else {
            idx = tail_;
            const int64_t old_key = nodes_[static_cast<size_t>(idx)].key;
            table_[static_cast<size_t>(old_key)] = -1;
            remove(idx);
        }
        nodes_[static_cast<size_t>(idx)].key = key;
        nodes_[static_cast<size_t>(idx)].val = val;
        table_[static_cast<size_t>(key)] = idx;
        push_front(idx);
        return val;
    }

    int64_t get(int64_t key) {
        const int32_t idx = table_[static_cast<size_t>(key)];
        if (idx < 0) return -1;
        remove(idx);
        push_front(idx);
        return nodes_[static_cast<size_t>(idx)].val;
    }

private:
    void remove(int32_t idx) {
        const int32_t p = nodes_[static_cast<size_t>(idx)].prev;
        const int32_t n = nodes_[static_cast<size_t>(idx)].next;
        if (p >= 0) {
            nodes_[static_cast<size_t>(p)].next = n;
        } else {
            head_ = n;
        }
        if (n >= 0) {
            nodes_[static_cast<size_t>(n)].prev = p;
        } else {
            tail_ = p;
        }
    }

    void push_front(int32_t idx) {
        nodes_[static_cast<size_t>(idx)].prev = -1;
        nodes_[static_cast<size_t>(idx)].next = head_;
        if (head_ >= 0) {
            nodes_[static_cast<size_t>(head_)].prev = idx;
        }
        head_ = idx;
        if (tail_ < 0) {
            tail_ = idx;
        }
    }

    std::vector<Node> nodes_;
    std::vector<int32_t> table_;
    int32_t head_ = -1;
    int32_t tail_ = -1;
    int32_t cap_ = 0;
    int32_t count_ = 0;
};

}  // namespace

int main() {
    LRU lru(1000, 3000);
    int64_t seed = 123456789;
    int64_t checksum = 0;

    for (int i = 0; i < 2500000; ++i) {
        seed = (seed * 1664525 + 1013904223) % 2147483647;
        const int64_t key = seed % 3000;
        const int64_t val = seed % 1000000;
        if ((seed & 1) == 0) {
            const int64_t res = lru.put(key, val);
            checksum = (checksum * 33 + res) % 1000000007;
        } else {
            const int64_t res = lru.get(key);
            checksum = (checksum * 33 + res) % 1000000007;
        }
    }

    std::printf("%lld\n", static_cast<long long>(checksum));
    return 0;
}
