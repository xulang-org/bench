#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {
constexpr int64_t MOD_V = 1000000007LL;
}

int main() {
    constexpr int n_cust = 8192;
    constexpr int ht_cap = 16384;
    constexpr uint64_t ht_mask = 16383ULL;
    constexpr int n_ord = 200000;

    uint64_t rng = 42424242ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    std::vector<int64_t> cust_id(n_cust);
    std::vector<int64_t> cust_reg(n_cust);
    std::vector<int64_t> cust_tier(n_cust);
    std::vector<int64_t> ht_key(ht_cap, -1);
    std::vector<int> ht_val(ht_cap, -1);

    for (int i = 0; i < n_cust; i++) {
        int64_t cid = 100000LL + static_cast<int64_t>(i) * 7LL + (next_rng() % 5LL);
        cust_id[i] = cid;
        cust_reg[i] = next_rng() % 16LL;
        cust_tier[i] = next_rng() % 4LL;
        int slot = static_cast<int>(((static_cast<uint64_t>(cid) * 2654435761ULL) >> 16) & ht_mask);
        while (ht_key[slot] != -1) {
            slot = (slot + 1) & static_cast<int>(ht_mask);
        }
        ht_key[slot] = cid;
        ht_val[slot] = i;
    }

    std::vector<int64_t> ord_cid(n_ord);
    std::vector<int64_t> ord_cat(n_ord);
    std::vector<int64_t> ord_amt(n_ord);
    std::vector<int64_t> ord_status(n_ord);

    for (int i = 0; i < n_ord; i++) {
        if ((next_rng() % 20LL) < 17LL) {
            ord_cid[i] = cust_id[next_rng() % n_cust];
        } else {
            ord_cid[i] = 9000000LL + (next_rng() % 50000LL);
        }
        ord_cat[i] = next_rng() % 32LL;
        ord_amt[i] = 100LL + (next_rng() % 2000LL);
        ord_status[i] = ((next_rng() % 5LL) != 0) ? 1 : 0;
    }

    std::array<int64_t, 512> grp_cnt{};
    std::array<int64_t, 512> grp_rev{};
    std::array<int, 512> active{};
    int64_t total_rows = 0;
    int64_t ck = 0;

    for (int rnd = 0; rnd < 16; rnd++) {
        int64_t min_amt = 350LL + static_cast<int64_t>(rnd) * 50LL;
        grp_cnt.fill(0);
        grp_rev.fill(0);

        for (int i = 0; i < n_ord; i++) {
            if (ord_status[i] != 1) continue;
            int64_t amt = ord_amt[i];
            if (amt < min_amt) continue;
            int64_t cid = ord_cid[i];
            int slot = static_cast<int>(((static_cast<uint64_t>(cid) * 2654435761ULL) >> 16) & ht_mask);
            int found = -1;
            while (ht_key[slot] != -1) {
                if (ht_key[slot] == cid) {
                    found = ht_val[slot];
                    break;
                }
                slot = (slot + 1) & static_cast<int>(ht_mask);
            }
            if (found == -1) continue;
            int64_t tier = cust_tier[found];
            if (tier == 0) continue;
            int gb = static_cast<int>(cust_reg[found] * 32LL + ord_cat[i]);
            grp_cnt[gb]++;
            grp_rev[gb] += amt * tier;
            total_rows++;
        }

        int acnt = 0;
        for (int b = 0; b < 512; b++) {
            if (grp_cnt[b] > 0) active[acnt++] = b;
        }
        for (int i = 1; i < acnt; i++) {
            int kb = active[i];
            int64_t kr = grp_rev[kb];
            int j = i - 1;
            while (j >= 0) {
                int jb = active[j];
                int64_t jr = grp_rev[jb];
                if (jr < kr || (jr == kr && jb > kb)) {
                    active[j + 1] = jb;
                    j--;
                } else {
                    break;
                }
            }
            active[j + 1] = kb;
        }
        for (int i = 0; i < acnt; i++) {
            int gb = active[i];
            int64_t row = (static_cast<int64_t>(gb) * 1000003LL + grp_cnt[gb] * 97LL + (grp_rev[gb] % MOD_V)) % MOD_V;
            ck = (ck * 31LL + row) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_rows), static_cast<long long>(ck));
    return 0;
}
