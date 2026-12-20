#include <array>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <mutex>
#include <thread>

namespace {

template <size_t Cap>
class BoundedChan {
public:
    void send(int64_t v) {
        std::unique_lock<std::mutex> lk(mu_);
        not_full_.wait(lk, [&] { return count_ < Cap; });
        buf_[(head_ + count_) % Cap] = v;
        ++count_;
        lk.unlock();
        not_empty_.notify_one();
    }

    int64_t recv() {
        std::unique_lock<std::mutex> lk(mu_);
        not_empty_.wait(lk, [&] { return count_ > 0; });
        int64_t v = buf_[head_];
        head_ = (head_ + 1) % Cap;
        --count_;
        lk.unlock();
        not_full_.notify_one();
        return v;
    }

private:
    std::mutex mu_;
    std::condition_variable not_empty_;
    std::condition_variable not_full_;
    std::array<int64_t, Cap> buf_{};
    size_t head_ = 0;
    size_t count_ = 0;
};

}  // namespace

int main() {
    BoundedChan<64> ch;
    constexpr int64_t N = 500000;
    std::thread producer([&]() {
        for (int64_t i = 0; i < N; ++i) {
            ch.send(i);
        }
    });
    int64_t s = 0;
    for (int64_t i = 0; i < N; ++i) {
        s += ch.recv();
    }
    producer.join();
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
