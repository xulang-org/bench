#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

struct SlabArena {
    std::vector<int64_t> mem;
    std::array<int, 256> page_cls{};
    std::array<int, 256> page_used{};
    std::array<int, 256> page_head{};
    std::array<int, 256> page_prev{};
    std::array<int, 256> page_next{};
    std::array<int, 256> page_in_list{};
    std::array<int, 6> cls_head{};
    std::array<int, 256> free_stack{};
    int free_top = 256;
    std::array<int, 6> class_sz{2, 4, 8, 16, 32, 64};
    int64_t page_allocs = 0;
    int64_t page_reclaims = 0;

    SlabArena() : mem(256U * 256U, 0) {
        for (int i = 0; i < 256; i++) {
            page_cls[i] = -1;
            page_used[i] = 0;
            page_head[i] = -1;
            page_prev[i] = -1;
            page_next[i] = -1;
            page_in_list[i] = 0;
            free_stack[i] = 255 - i;
        }
        cls_head.fill(-1);
    }

    void list_push(int cls, int pg) {
        int h = cls_head[cls];
        page_prev[pg] = -1;
        page_next[pg] = h;
        if (h != -1) page_prev[h] = pg;
        cls_head[cls] = pg;
        page_in_list[pg] = 1;
    }

    void list_remove(int cls, int pg) {
        int pr = page_prev[pg];
        int nx = page_next[pg];
        if (pr != -1) page_next[pr] = nx;
        else cls_head[cls] = nx;
        if (nx != -1) page_prev[nx] = pr;
        page_prev[pg] = -1;
        page_next[pg] = -1;
        page_in_list[pg] = 0;
    }

    int alloc(int cls) {
        int pg = cls_head[cls];
        if (pg == -1) {
            if (free_top == 0) return -1;
            free_top--;
            pg = free_stack[free_top];
            page_allocs++;
            page_cls[pg] = cls;
            page_used[pg] = 0;
            int sz = class_sz[cls];
            int base = pg << 8;
            int cnt = 256 / sz;
            for (int j = 0; j < cnt - 1; j++) {
                mem[base + j * sz] = base + (j + 1) * sz;
            }
            mem[base + (cnt - 1) * sz] = -1;
            page_head[pg] = base;
            list_push(cls, pg);
        }
        int ptr = page_head[pg];
        int nxt_ptr = static_cast<int>(mem[ptr]);
        page_head[pg] = nxt_ptr;
        page_used[pg]++;
        if (nxt_ptr == -1) list_remove(cls, pg);
        return ptr;
    }

    void free_ptr(int ptr) {
        int pg = ptr >> 8;
        int cls = page_cls[pg];
        int was_full = (page_head[pg] == -1) ? 1 : 0;
        mem[ptr] = page_head[pg];
        page_head[pg] = ptr;
        page_used[pg]--;
        if (page_used[pg] == 0) {
            if (page_in_list[pg] == 1) list_remove(cls, pg);
            page_cls[pg] = -1;
            page_head[pg] = -1;
            free_stack[free_top++] = pg;
            page_reclaims++;
        } else if (was_full == 1) {
            list_push(cls, pg);
        }
    }
};

}  // namespace

int main() {
    constexpr int live = 1024;
    SlabArena s;
    uint64_t rng = 31415926ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    std::array<int, live> live_ptr{};
    std::array<int, live> live_cls{};
    live_ptr.fill(-1);

    int64_t alloc_ok = 0;
    int64_t ck = 0;
    for (int64_t op_i = 0; op_i < 600000; op_i++) {
        int slot = static_cast<int>(next_rng() & 1023LL);
        if ((op_i & 4095LL) == 4095LL) {
            for (int k = 0; k < live; k += 3) {
                int p = live_ptr[k];
                if (p != -1) {
                    int sz = s.class_sz[live_cls[k]];
                    ck = (ck * 31LL + s.mem[p] + s.mem[p + sz - 1]) % MOD_V;
                    s.free_ptr(p);
                    live_ptr[k] = -1;
                }
            }
        }
        if (live_ptr[slot] != -1) {
            int p = live_ptr[slot];
            int sz = s.class_sz[live_cls[slot]];
            ck = (ck * 31LL + s.mem[p] + s.mem[p + sz - 1]) % MOD_V;
            s.free_ptr(p);
            live_ptr[slot] = -1;
        } else {
            int64_t r = next_rng() % 100LL;
            int cls = 5;
            if (r < 35) cls = 0;
            else if (r < 60) cls = 1;
            else if (r < 78) cls = 2;
            else if (r < 90) cls = 3;
            else if (r < 97) cls = 4;
            int p = s.alloc(cls);
            if (p >= 0) {
                int sz = s.class_sz[cls];
                int64_t tag = (op_i * 13LL + static_cast<int64_t>(cls) * 7LL + 1LL) % MOD_V;
                s.mem[p] = tag;
                s.mem[p + sz - 1] = (tag ^ (static_cast<int64_t>(p) * 3LL)) % MOD_V;
                live_ptr[slot] = p;
                live_cls[slot] = cls;
                alloc_ok++;
            }
        }
    }

    for (int k = 0; k < live; k++) {
        int p = live_ptr[k];
        if (p != -1) {
            int sz = s.class_sz[live_cls[k]];
            ck = (ck * 31LL + s.mem[p] + s.mem[p + sz - 1]) % MOD_V;
            s.free_ptr(p);
            live_ptr[k] = -1;
        }
    }
    ck = (ck * 37LL + s.page_allocs * 17LL + s.page_reclaims) % MOD_V;
    std::printf("%lld\n%lld\n", static_cast<long long>(alloc_ok), static_cast<long long>(ck));
    return 0;
}
