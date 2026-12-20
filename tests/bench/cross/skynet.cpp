#include <algorithm>
#include <atomic>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <deque>
#include <limits>
#include <mutex>
#include <thread>
#include <vector>

namespace {

constexpr size_t NO_PARENT = std::numeric_limits<size_t>::max();

struct Node {
    std::atomic<size_t> parent{NO_PARENT};
    std::atomic<size_t> remaining{0};
    std::atomic<int64_t> sum{0};
};

struct Task {
    int64_t num;
    int64_t size;
    size_t parent;
};

struct Pool {
    std::mutex q_mu;
    std::condition_variable q_cv;
    std::deque<Task> queue;
    bool shutdown = false;

    std::mutex done_mu;
    std::condition_variable done_cv;
    bool done = false;
};

void complete_node(std::vector<Node>& nodes, size_t idx, int64_t val, Pool& pool) {
    while (true) {
        Node& node = nodes[idx];
        node.sum.fetch_add(val, std::memory_order_relaxed);
        if (node.remaining.fetch_sub(1, std::memory_order_acq_rel) != 1) {
            return;
        }
        val = node.sum.load(std::memory_order_acquire);
        size_t par = node.parent.load(std::memory_order_acquire);
        if (par == NO_PARENT) {
            {
                std::lock_guard<std::mutex> lk(pool.done_mu);
                pool.done = true;
            }
            pool.done_cv.notify_one();
            return;
        }
        idx = par;
    }
}

int64_t run_skynet(int64_t size, int64_t div, unsigned workers) {
    size_t max_nodes = static_cast<size_t>((size - 1) / (div - 1)) + 2;
    std::vector<Node> nodes(max_nodes);
    nodes[0].remaining.store(1, std::memory_order_relaxed);
    std::atomic<size_t> next_node{1};

    Pool pool;
    pool.queue.push_back(Task{0, size, 0});

    std::vector<std::thread> threads;
    threads.reserve(workers);
    for (unsigned w = 0; w < workers; ++w) {
        threads.emplace_back([&]() {
            std::vector<Task> local;
            local.reserve(32);
            while (true) {
                Task task{};
                if (!local.empty()) {
                    task = local.back();
                    local.pop_back();
                } else {
                    std::unique_lock<std::mutex> lk(pool.q_mu);
                    pool.q_cv.wait(lk, [&] { return !pool.queue.empty() || pool.shutdown; });
                    if (pool.queue.empty() && pool.shutdown) {
                        return;
                    }
                    task = pool.queue.front();
                    pool.queue.pop_front();
                }

                if (task.size == 1) {
                    complete_node(nodes, task.parent, task.num, pool);
                } else {
                    int64_t sub = task.size / div;
                    size_t my_idx = next_node.fetch_add(1, std::memory_order_relaxed);
                    nodes[my_idx].parent.store(task.parent, std::memory_order_relaxed);
                    nodes[my_idx].sum.store(0, std::memory_order_relaxed);
                    nodes[my_idx].remaining.store(static_cast<size_t>(div), std::memory_order_release);
                    {
                        std::lock_guard<std::mutex> lk(pool.q_mu);
                        for (int64_t i = 0; i < div - 1; ++i) {
                            pool.queue.push_back(Task{task.num + i * sub, sub, my_idx});
                        }
                    }
                    pool.q_cv.notify_all();
                    local.push_back(Task{task.num + (div - 1) * sub, sub, my_idx});
                }
            }
        });
    }

    {
        std::unique_lock<std::mutex> lk(pool.done_mu);
        pool.done_cv.wait(lk, [&] { return pool.done; });
    }
    {
        std::lock_guard<std::mutex> lk(pool.q_mu);
        pool.shutdown = true;
    }
    pool.q_cv.notify_all();
    for (auto& th : threads) {
        th.join();
    }
    return nodes[0].sum.load(std::memory_order_acquire);
}

}  // namespace

int main() {
    unsigned hw = std::thread::hardware_concurrency();
    unsigned workers = std::min<unsigned>(hw == 0 ? 8u : hw, 16u);
    int64_t total = 0;
    for (int i = 0; i < 2; ++i) {
        total += run_skynet(1000, 10, workers);
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
