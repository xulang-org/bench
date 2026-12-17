#include <array>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <mutex>
#include <thread>
#include <vector>

namespace {

constexpr int N_WORKERS = 503;
constexpr int64_t N_HOPS = 100000;

struct NodeSlot {
    std::mutex mu;
    std::condition_variable cv;
    bool has_msg = false;
    int64_t token = 0;
    int64_t id = 0;
    int next_idx = 0;
};

void ring_send(std::array<NodeSlot, N_WORKERS>& ring, int idx, int64_t val) {
    NodeSlot& s = ring[static_cast<size_t>(idx)];
    {
        std::lock_guard<std::mutex> lk(s.mu);
        s.token = val;
        s.has_msg = true;
    }
    s.cv.notify_one();
}

}  // namespace

int main() {
    std::array<NodeSlot, N_WORKERS> ring;
    for (int i = 0; i < N_WORKERS; ++i) {
        ring[static_cast<size_t>(i)].id = static_cast<int64_t>(i + 1);
        ring[static_cast<size_t>(i)].next_idx = (i + 1) % N_WORKERS;
    }

    int64_t winner = 0;
    std::vector<std::thread> threads;
    threads.reserve(N_WORKERS);
    for (int i = 0; i < N_WORKERS; ++i) {
        threads.emplace_back([&, i]() {
            NodeSlot& me = ring[static_cast<size_t>(i)];
            for (;;) {
                int64_t v = 0;
                {
                    std::unique_lock<std::mutex> lk(me.mu);
                    me.cv.wait(lk, [&] { return me.has_msg; });
                    v = me.token;
                    me.has_msg = false;
                }
                if (v < 0) {
                    if (v < -1) {
                        ring_send(ring, me.next_idx, v + 1);
                    }
                    break;
                }
                if (v == 0) {
                    winner = me.id;
                    ring_send(ring, me.next_idx, -(N_WORKERS - 1));
                    break;
                }
                ring_send(ring, me.next_idx, v - 1);
            }
        });
    }

    ring_send(ring, 0, N_HOPS);
    for (auto& th : threads) {
        th.join();
    }
    std::printf("%lld\n", static_cast<long long>(winner));
    return 0;
}
