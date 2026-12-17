#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

class Deque {
public:
    Deque() : buf_(16, 0), mask_(15) {}

    void push_back(int64_t val) {
        if (count_ == buf_.size()) {
            grow();
        }
        buf_[tail_] = val;
        tail_ = (tail_ + 1) & mask_;
        ++count_;
    }

    void push_front(int64_t val) {
        if (count_ == buf_.size()) {
            grow();
        }
        head_ = (head_ - 1) & mask_;
        buf_[head_] = val;
        ++count_;
    }

    int64_t pop_front() {
        if (count_ == 0) return 0;
        const int64_t val = buf_[head_];
        head_ = (head_ + 1) & mask_;
        --count_;
        return val;
    }

    int64_t pop_back() {
        if (count_ == 0) return 0;
        tail_ = (tail_ - 1) & mask_;
        const int64_t val = buf_[tail_];
        --count_;
        return val;
    }

    bool empty() const noexcept { return count_ == 0; }

private:
    void grow() {
        const size_t new_cap = buf_.size() * 2;
        std::vector<int64_t> new_buf(new_cap, 0);
        for (size_t j = 0; j < count_; ++j) {
            new_buf[j] = buf_[(head_ + j) & mask_];
        }
        buf_ = std::move(new_buf);
        mask_ = new_cap - 1;
        head_ = 0;
        tail_ = count_;
    }

    std::vector<int64_t> buf_;
    size_t head_ = 0;
    size_t tail_ = 0;
    size_t count_ = 0;
    size_t mask_ = 0;
};

}  // namespace

int main() {
    Deque q;
    int64_t seed = 123456789;
    int64_t checksum = 0;

    for (int i = 0; i < 5000000; ++i) {
        seed = (seed * 1664525 + 1013904223) % 2147483647;
        const int64_t op = seed % 4;
        if (op == 0) {
            q.push_back(seed);
        } else if (op == 1) {
            q.push_front(seed);
        } else if (op == 2) {
            const int64_t v = q.pop_front();
            checksum = (checksum * 33 + v) % 1000000007;
        } else {
            const int64_t v = q.pop_back();
            checksum = (checksum * 33 + v) % 1000000007;
        }
    }

    while (!q.empty()) {
        const int64_t v = q.pop_front();
        checksum = (checksum * 33 + v) % 1000000007;
    }

    std::printf("%lld\n", static_cast<long long>(checksum));
    return 0;
}
