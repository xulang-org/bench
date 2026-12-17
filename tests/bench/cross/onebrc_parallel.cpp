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
constexpr int N_CHUNKS = 64;
constexpr int N_ST = 128;
constexpr int ROWS = 49152;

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
    std::array<int64_t, N_ST> st_min{};
    std::array<int64_t, N_ST> st_max{};
    std::array<int64_t, N_ST> st_sum{};
    std::array<int64_t, N_ST> st_cnt{};
    std::array<uint8_t, 16> line{};

    for (;;) {
        int64_t tid = rx.recv();
        if (tid < 0) {
            break;
        }
        st_min.fill(99999);
        st_max.fill(-99999);
        st_sum.fill(0);
        st_cnt.fill(0);

        int64_t rng = (tid + 1) * 1000003LL + 77777LL;
        for (int r = 0; r < ROWS; ++r) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int sid = static_cast<int>((rng >> 8) & 127);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t t_val = (rng % 999) - 499;

            line[0] = 'S';
            line[1] = static_cast<uint8_t>('0' + (sid / 100));
            line[2] = static_cast<uint8_t>('0' + ((sid / 10) % 10));
            line[3] = static_cast<uint8_t>('0' + (sid % 10));
            line[4] = ';';
            size_t slen = 5;
            int64_t tv = t_val;
            if (t_val < 0) {
                line[slen++] = '-';
                tv = -t_val;
            }
            int64_t whole = tv / 10;
            int64_t frac = tv % 10;
            if (whole >= 10) {
                line[slen++] = static_cast<uint8_t>('0' + (whole / 10));
            }
            line[slen] = static_cast<uint8_t>('0' + (whole % 10));
            line[slen + 1] = '.';
            line[slen + 2] = static_cast<uint8_t>('0' + frac);
            line[slen + 3] = '\n';

            size_t pos = 1;
            int psid = 0;
            while (line[pos] != ';') {
                psid = psid * 10 + static_cast<int>(line[pos] - '0');
                ++pos;
            }
            ++pos;
            bool neg = false;
            if (line[pos] == '-') {
                neg = true;
                ++pos;
            }
            int64_t ptemp = 0;
            while (line[pos] != '\n') {
                uint8_t b = line[pos];
                if (b != '.') {
                    ptemp = ptemp * 10 + static_cast<int64_t>(b - '0');
                }
                ++pos;
            }
            if (neg) {
                ptemp = -ptemp;
            }
            size_t idx = static_cast<size_t>(psid);
            if (ptemp < st_min[idx]) st_min[idx] = ptemp;
            if (ptemp > st_max[idx]) st_max[idx] = ptemp;
            st_sum[idx] += ptemp;
            st_cnt[idx] += 1;
        }

        int64_t lh = tid + 1;
        for (size_t s = 0; s < N_ST; ++s) {
            if (st_cnt[s] > 0) {
                int64_t mn_m = ((st_min[s] % MOD_V) + MOD_V) % MOD_V;
                int64_t sm_m = ((st_sum[s] % MOD_V) + MOD_V) % MOD_V;
                int64_t mx_m = ((st_max[s] % MOD_V) + MOD_V) % MOD_V;
                lh = (lh * 131LL + mn_m + sm_m * 3LL + mx_m * 7LL + st_cnt[s] * 13LL) % MOD_V;
            }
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

    for (int tid = 0; tid < N_CHUNKS; ++tid) {
        job_ch[static_cast<size_t>(tid & 7)].send(static_cast<int64_t>(tid));
    }
    for (int w = 0; w < N_WORKERS; ++w) {
        job_ch[static_cast<size_t>(w)].send(-1);
    }

    std::array<int64_t, N_CHUNKS> slot_hash{};
    for (int i = 0; i < N_CHUNKS; ++i) {
        int64_t packed = res_ch.recv();
        slot_hash[static_cast<size_t>(packed & 127)] = packed >> 7;
    }

    for (auto& th : threads) {
        th.join();
    }

    int64_t ck = 0;
    for (int tid = 0; tid < N_CHUNKS; ++tid) {
        ck = (ck * 31LL + slot_hash[static_cast<size_t>(tid)]) % MOD_V;
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(N_CHUNKS * ROWS),
                static_cast<long long>(ck));
    return 0;
}
