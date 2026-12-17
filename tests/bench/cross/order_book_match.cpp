#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int PMAX = 2048;
constexpr int MAX_ORD = 262144;

struct OrderBook {
    std::array<int, PMAX> b_head{};
    std::array<int, PMAX> b_tail{};
    std::array<int, PMAX> a_head{};
    std::array<int, PMAX> a_tail{};
    std::vector<int> o_side;
    std::vector<int> o_px;
    std::vector<int64_t> o_qty;
    std::vector<int> o_act;
    std::vector<int> o_prev;
    std::vector<int> o_next;

    OrderBook()
        : o_side(MAX_ORD, 0),
          o_px(MAX_ORD, 0),
          o_qty(MAX_ORD, 0),
          o_act(MAX_ORD, 0),
          o_prev(MAX_ORD, -1),
          o_next(MAX_ORD, -1) {
        b_head.fill(-1);
        b_tail.fill(-1);
        a_head.fill(-1);
        a_tail.fill(-1);
    }

    void push(std::array<int, PMAX>& head, std::array<int, PMAX>& tail, int px, int oid) {
        int t = tail[px];
        o_prev[oid] = t;
        o_next[oid] = -1;
        if (t != -1) o_next[t] = oid;
        else head[px] = oid;
        tail[px] = oid;
    }

    void unlink(std::array<int, PMAX>& head, std::array<int, PMAX>& tail, int px, int oid) {
        int pr = o_prev[oid];
        int nx = o_next[oid];
        if (pr != -1) o_next[pr] = nx;
        else head[px] = nx;
        if (nx != -1) o_prev[nx] = pr;
        else tail[px] = pr;
        o_prev[oid] = -1;
        o_next[oid] = -1;
    }
};

}  // namespace

int main() {
    OrderBook ob;
    uint64_t rng = 70707070ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    int best_bid = -1;
    int best_ask = PMAX;
    int next_id = 0;
    int64_t trades = 0;
    int64_t cancels = 0;
    int64_t ck = 0;

    for (int ev = 0; ev < 250000; ev++) {
        int64_t r = next_rng() % 10LL;
        if (r < 2 && next_id > 0) {
            int win = (next_id < 4096) ? next_id : 4096;
            int cid = next_id - 1 - static_cast<int>(next_rng() % static_cast<int64_t>(win));
            if (ob.o_act[cid] == 1) {
                int px = ob.o_px[cid];
                if (ob.o_side[cid] == 0) {
                    ob.unlink(ob.b_head, ob.b_tail, px, cid);
                    if (px == best_bid && ob.b_head[px] == -1) {
                        while (best_bid >= 0 && ob.b_head[best_bid] == -1) best_bid--;
                    }
                } else {
                    ob.unlink(ob.a_head, ob.a_tail, px, cid);
                    if (px == best_ask && ob.a_head[px] == -1) {
                        while (best_ask < PMAX && ob.a_head[best_ask] == -1) best_ask++;
                    }
                }
                ob.o_act[cid] = 0;
                cancels++;
            }
        } else {
            int side = static_cast<int>((next_rng() >> 16) & 1LL);
            int mid = 1024;
            if (best_bid >= 0 && best_ask < PMAX) mid = (best_bid + best_ask) >> 1;
            else if (best_bid >= 0) mid = best_bid;
            else if (best_ask < PMAX) mid = best_ask;

            int px = mid + static_cast<int>(next_rng() % 41LL) - 20;
            if (px < 1) px = 1;
            if (px > PMAX - 2) px = PMAX - 2;
            int64_t qty = 1LL + (next_rng() % 50LL);

            if (side == 0) {
                while (qty > 0 && best_ask <= px) {
                    int oid = ob.a_head[best_ask];
                    int64_t fill = (qty < ob.o_qty[oid]) ? qty : ob.o_qty[oid];
                    qty -= fill;
                    ob.o_qty[oid] -= fill;
                    trades++;
                    ck = (ck * 31LL + fill * 1009LL + static_cast<int64_t>(best_ask)) % MOD_V;
                    if (ob.o_qty[oid] == 0) {
                        ob.unlink(ob.a_head, ob.a_tail, best_ask, oid);
                        ob.o_act[oid] = 0;
                        if (ob.a_head[best_ask] == -1) {
                            while (best_ask < PMAX && ob.a_head[best_ask] == -1) best_ask++;
                        }
                    }
                }
                if (qty > 0) {
                    int oid = next_id++;
                    ob.o_side[oid] = 0;
                    ob.o_px[oid] = px;
                    ob.o_qty[oid] = qty;
                    ob.o_act[oid] = 1;
                    ob.push(ob.b_head, ob.b_tail, px, oid);
                    if (px > best_bid) best_bid = px;
                }
            } else {
                while (qty > 0 && best_bid >= px) {
                    int oid = ob.b_head[best_bid];
                    int64_t fill = (qty < ob.o_qty[oid]) ? qty : ob.o_qty[oid];
                    qty -= fill;
                    ob.o_qty[oid] -= fill;
                    trades++;
                    ck = (ck * 31LL + fill * 1009LL + static_cast<int64_t>(best_bid)) % MOD_V;
                    if (ob.o_qty[oid] == 0) {
                        ob.unlink(ob.b_head, ob.b_tail, best_bid, oid);
                        ob.o_act[oid] = 0;
                        if (ob.b_head[best_bid] == -1) {
                            while (best_bid >= 0 && ob.b_head[best_bid] == -1) best_bid--;
                        }
                    }
                }
                if (qty > 0) {
                    int oid = next_id++;
                    ob.o_side[oid] = 1;
                    ob.o_px[oid] = px;
                    ob.o_qty[oid] = qty;
                    ob.o_act[oid] = 1;
                    ob.push(ob.a_head, ob.a_tail, px, oid);
                    if (px < best_ask) best_ask = px;
                }
            }
        }
    }

    ck = (ck * 37LL + cancels * 17LL + static_cast<int64_t>(best_bid + 1) * 7LL + static_cast<int64_t>(best_ask)) % MOD_V;
    std::printf("%lld\n%lld\n", static_cast<long long>(trades), static_cast<long long>(ck));
    return 0;
}
