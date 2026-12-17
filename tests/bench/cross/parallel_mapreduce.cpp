#include <array>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <mutex>
#include <thread>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_WORKERS = 8;
constexpr int N_TASKS = 64;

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

void worker_fn(BoundedChan<16>& rx, BoundedChan<64>& res_tx) {
    std::array<int64_t, 256> hist{};
    for (;;) {
        int64_t tid = rx.recv();
        if (tid < 0) {
            return;
        }
        hist.fill(0);
        int64_t rng = (tid + 1) * 1000003LL + 98765LL;
        for (int i = 0; i < 131072; ++i) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            size_t bkt = static_cast<size_t>((rng >> 8) & 255);
            int64_t val = 1 + ((rng >> 16) & 1023);
            hist[bkt] += val;
        }
        int64_t lh = tid + 1;
        for (size_t b = 0; b < 256; ++b) {
            lh = (lh * 131LL + hist[b]) % MOD_V;
        }
        res_tx.send(lh * 128LL + tid);
    }
}

}  // namespace

int main() {
    std::array<BoundedChan<16>, N_WORKERS> job_ch;
    BoundedChan<64> res_ch;

    std::vector<std::thread> threads;
    threads.reserve(N_WORKERS);
    for (int w = 0; w < N_WORKERS; ++w) {
        threads.emplace_back([&, w]() { worker_fn(job_ch[static_cast<size_t>(w)], res_ch); });
    }

    for (int tid = 0; tid < N_TASKS; ++tid) {
        job_ch[static_cast<size_t>(tid & 7)].send(static_cast<int64_t>(tid));
    }
    for (int w = 0; w < N_WORKERS; ++w) {
        job_ch[static_cast<size_t>(w)].send(-1);
    }

    std::array<int64_t, N_TASKS> slot_hash{};
    for (int i = 0; i < N_TASKS; ++i) {
        int64_t packed = res_ch.recv();
        slot_hash[static_cast<size_t>(packed & 127)] = packed >> 7;
    }

    for (auto& th : threads) {
        th.join();
    }

    int64_t ck = 0;
    for (int tid = 0; tid < N_TASKS; ++tid) {
        ck = (ck * 31LL + slot_hash[static_cast<size_t>(tid)]) % MOD_V;
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(N_TASKS * 131072),
                static_cast<long long>(ck));
    return 0;
}
