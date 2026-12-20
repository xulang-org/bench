#include <array>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <thread>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_WORKERS = 8;
constexpr int N_BATCHES = 64;
constexpr int N_CMDS = 20480;
constexpr int HT_CAP = 1024;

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

int append_int_bytes(uint8_t* buf, int pos, int64_t val) {
    int p = pos;
    int64_t v = val;
    if (v == 0) {
        buf[p] = '0';
        return p + 1;
    }
    if (v < 0) {
        buf[p++] = '-';
        v = -v;
    }
    int64_t div = 1;
    while (v / div >= 10) {
        div *= 10;
    }
    while (div > 0) {
        buf[p++] = static_cast<uint8_t>('0' + (v / div));
        v %= div;
        div /= 10;
    }
    return p;
}

void worker_fn(BoundedChan<16>& rx, BoundedChan<64>& res_tx) {
    std::array<uint8_t, HT_CAP> ht_state{};
    std::array<int64_t, HT_CAP> ht_key{};
    std::array<int64_t, HT_CAP> ht_val{};
    std::array<uint8_t, 64> cmd_buf{};
    std::array<uint8_t, 64> resp_buf{};

    for (;;) {
        int64_t tid = rx.recv();
        if (tid < 0) {
            break;
        }
        ht_state.fill(0);
        ht_key.fill(0);
        ht_val.fill(0);

        int64_t rng = (tid + 1) * 1000003LL + 314159LL;
        int64_t lh = tid + 1;
        for (int c = 0; c < N_CMDS; ++c) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int op = static_cast<int>((rng >> 8) & 3);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int kid = static_cast<int>((rng >> 8) & 511);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t val = (rng >> 8) % 100000LL;

            int cp = 0;
            cmd_buf[static_cast<size_t>(cp)] = '*';
            cmd_buf[static_cast<size_t>(cp + 1)] = (op == 0 ? '3' : '2');
            cmd_buf[static_cast<size_t>(cp + 2)] = '\r';
            cmd_buf[static_cast<size_t>(cp + 3)] = '\n';
            cp += 4;
            if (op == 0) {
                std::memcpy(&cmd_buf[static_cast<size_t>(cp)], "$3\r\nSET\r\n", 9);
                cp += 9;
            } else if (op == 1) {
                std::memcpy(&cmd_buf[static_cast<size_t>(cp)], "$3\r\nGET\r\n", 9);
                cp += 9;
            } else if (op == 2) {
                std::memcpy(&cmd_buf[static_cast<size_t>(cp)], "$4\r\nINCR\r\n", 10);
                cp += 10;
            } else {
                std::memcpy(&cmd_buf[static_cast<size_t>(cp)], "$3\r\nDEL\r\n", 9);
                cp += 9;
            }
            std::memcpy(&cmd_buf[static_cast<size_t>(cp)], "$4\r\nK", 5);
            cmd_buf[static_cast<size_t>(cp + 5)] = static_cast<uint8_t>('0' + (kid / 100));
            cmd_buf[static_cast<size_t>(cp + 6)] = static_cast<uint8_t>('0' + ((kid / 10) % 10));
            cmd_buf[static_cast<size_t>(cp + 7)] = static_cast<uint8_t>('0' + (kid % 10));
            cmd_buf[static_cast<size_t>(cp + 8)] = '\r';
            cmd_buf[static_cast<size_t>(cp + 9)] = '\n';
            cp += 10;
            if (op == 0) {
                std::memcpy(&cmd_buf[static_cast<size_t>(cp)], "$5\r\n", 4);
                cmd_buf[static_cast<size_t>(cp + 4)] = static_cast<uint8_t>('0' + (val / 10000));
                cmd_buf[static_cast<size_t>(cp + 5)] = static_cast<uint8_t>('0' + ((val / 1000) % 10));
                cmd_buf[static_cast<size_t>(cp + 6)] = static_cast<uint8_t>('0' + ((val / 100) % 10));
                cmd_buf[static_cast<size_t>(cp + 7)] = static_cast<uint8_t>('0' + ((val / 10) % 10));
                cmd_buf[static_cast<size_t>(cp + 8)] = static_cast<uint8_t>('0' + (val % 10));
                cmd_buf[static_cast<size_t>(cp + 9)] = '\r';
                cmd_buf[static_cast<size_t>(cp + 10)] = '\n';
            }

            int p = 1;
            int argc = static_cast<int>(cmd_buf[static_cast<size_t>(p)] - '0');
            p += 4;
            int cmd_len = static_cast<int>(cmd_buf[static_cast<size_t>(p)] - '0');
            p += 3;
            uint8_t cmd_c0 = cmd_buf[static_cast<size_t>(p)];
            p += cmd_len + 3;
            int key_len = static_cast<int>(cmd_buf[static_cast<size_t>(p)] - '0');
            p += 3;
            int64_t kh = 2166136261LL;
            int k_end = p + key_len;
            while (p < k_end) {
                kh = ((kh ^ static_cast<int64_t>(cmd_buf[static_cast<size_t>(p)])) * 16777619LL) & 2147483647LL;
                ++p;
            }
            p += 2;
            int64_t pval = 0;
            if (argc == 3) {
                p += 1;
                int vlen = 0;
                while (cmd_buf[static_cast<size_t>(p)] != '\r') {
                    vlen = vlen * 10 + static_cast<int>(cmd_buf[static_cast<size_t>(p)] - '0');
                    ++p;
                }
                p += 2;
                int vend = p + vlen;
                while (p < vend) {
                    pval = pval * 10 + static_cast<int64_t>(cmd_buf[static_cast<size_t>(p)] - '0');
                    ++p;
                }
            }

            int slot = static_cast<int>(kh & 1023);
            int first_tomb = -1;
            int found = -1;
            for (int pr = 0; pr < HT_CAP; ++pr) {
                uint8_t st = ht_state[static_cast<size_t>(slot)];
                if (st == 0) {
                    break;
                } else if (st == 2) {
                    if (first_tomb == -1) first_tomb = slot;
                } else if (ht_key[static_cast<size_t>(slot)] == kh) {
                    found = slot;
                    break;
                }
                slot = (slot + 1) & 1023;
            }

            int rp = 0;
            if (cmd_c0 == 'S') {
                int dst = found != -1 ? found : (first_tomb != -1 ? first_tomb : slot);
                if (found == -1) {
                    ht_state[static_cast<size_t>(dst)] = 1;
                    ht_key[static_cast<size_t>(dst)] = kh;
                }
                ht_val[static_cast<size_t>(dst)] = pval;
                std::memcpy(resp_buf.data(), "+OK\r\n", 5);
                rp = 5;
            } else if (cmd_c0 == 'G') {
                if (found == -1) {
                    std::memcpy(resp_buf.data(), "$-1\r\n", 5);
                    rp = 5;
                } else {
                    int64_t gv = ht_val[static_cast<size_t>(found)];
                    resp_buf[0] = '$';
                    int64_t nd = 1;
                    int64_t tmp_v = gv < 0 ? -gv : gv;
                    while (tmp_v >= 10) {
                        ++nd;
                        tmp_v /= 10;
                    }
                    int lp = append_int_bytes(resp_buf.data(), 1, nd);
                    resp_buf[static_cast<size_t>(lp)] = '\r';
                    resp_buf[static_cast<size_t>(lp + 1)] = '\n';
                    rp = append_int_bytes(resp_buf.data(), lp + 2, gv);
                    resp_buf[static_cast<size_t>(rp)] = '\r';
                    resp_buf[static_cast<size_t>(rp + 1)] = '\n';
                    rp += 2;
                }
            } else if (cmd_c0 == 'I') {
                int dst = found;
                if (dst == -1) {
                    dst = first_tomb != -1 ? first_tomb : slot;
                    ht_state[static_cast<size_t>(dst)] = 1;
                    ht_key[static_cast<size_t>(dst)] = kh;
                    ht_val[static_cast<size_t>(dst)] = 0;
                }
                ht_val[static_cast<size_t>(dst)] += 1;
                resp_buf[0] = ':';
                rp = append_int_bytes(resp_buf.data(), 1, ht_val[static_cast<size_t>(dst)]);
                resp_buf[static_cast<size_t>(rp)] = '\r';
                resp_buf[static_cast<size_t>(rp + 1)] = '\n';
                rp += 2;
            } else {
                uint8_t deleted = 0;
                if (found != -1) {
                    ht_state[static_cast<size_t>(found)] = 2;
                    deleted = 1;
                }
                resp_buf[0] = ':';
                resp_buf[1] = static_cast<uint8_t>('0' + deleted);
                resp_buf[2] = '\r';
                resp_buf[3] = '\n';
                rp = 4;
            }

            int64_t rh = static_cast<int64_t>(rp);
            for (int bi = 0; bi < rp; ++bi) {
                rh = (rh * 37LL + static_cast<int64_t>(resp_buf[static_cast<size_t>(bi)])) % MOD_V;
            }
            lh = (lh * 131LL + rh) % MOD_V;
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

    for (int tid = 0; tid < N_BATCHES; ++tid) {
        job_ch[static_cast<size_t>(tid & 7)].send(static_cast<int64_t>(tid));
    }
    for (int w = 0; w < N_WORKERS; ++w) {
        job_ch[static_cast<size_t>(w)].send(-1);
    }

    std::array<int64_t, N_BATCHES> slot_hash{};
    for (int i = 0; i < N_BATCHES; ++i) {
        int64_t packed = res_ch.recv();
        slot_hash[static_cast<size_t>(packed & 127)] = packed >> 7;
    }

    for (auto& th : threads) {
        th.join();
    }

    int64_t ck = 0;
    for (int tid = 0; tid < N_BATCHES; ++tid) {
        ck = (ck * 31LL + slot_hash[static_cast<size_t>(tid)]) % MOD_V;
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(N_BATCHES * N_CMDS),
                static_cast<long long>(ck));
    return 0;
}
