#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_BOXES = 10000;
constexpr int MAX_NODES = 4096;

inline int64_t rect_area(int64_t ax1, int64_t ay1, int64_t ax2, int64_t ay2) {
    return (ax2 - ax1) * (ay2 - ay1);
}

inline int64_t box_dist_sq(int64_t px, int64_t py, int64_t ax1, int64_t ay1,
                           int64_t ax2, int64_t ay2) {
    int64_t dx = px < ax1 ? ax1 - px : (px > ax2 ? px - ax2 : 0);
    int64_t dy = py < ay1 ? ay1 - py : (py > ay2 ? py - ay2 : 0);
    return dx * dx + dy * dy;
}

struct RTree {
    std::vector<int32_t> is_leaf;
    std::vector<int32_t> count;
    std::vector<int32_t> parent;
    std::vector<int64_t> x1, y1, x2, y2;
    std::vector<int32_t> children;
    int n_nodes = 1;
    int root = 0;

    explicit RTree(int max_nodes)
        : is_leaf(static_cast<size_t>(max_nodes), 0),
          count(static_cast<size_t>(max_nodes), 0),
          parent(static_cast<size_t>(max_nodes), -1),
          x1(static_cast<size_t>(max_nodes), 0),
          y1(static_cast<size_t>(max_nodes), 0),
          x2(static_cast<size_t>(max_nodes), 0),
          y2(static_cast<size_t>(max_nodes), 0),
          children(static_cast<size_t>(max_nodes * 16), -1) {
        is_leaf[0] = 1;
    }

    void recompute_bbox(int node, const std::vector<int64_t>& bx1,
                        const std::vector<int64_t>& by1,
                        const std::vector<int64_t>& bx2,
                        const std::vector<int64_t>& by2) {
        auto un = static_cast<size_t>(node);
        int cnt = count[un];
        if (cnt == 0) return;
        size_t off = un * 16;
        int is_lf = is_leaf[un];
        int64_t mx1 = 2000000000;
        int64_t my1 = 2000000000;
        int64_t mx2 = -2000000000;
        int64_t my2 = -2000000000;
        for (int i = 0; i < cnt; ++i) {
            auto cid = static_cast<size_t>(children[off + static_cast<size_t>(i)]);
            int64_t cx1, cy1, cx2, cy2;
            if (is_lf) {
                cx1 = bx1[cid]; cy1 = by1[cid]; cx2 = bx2[cid]; cy2 = by2[cid];
            } else {
                cx1 = x1[cid]; cy1 = y1[cid]; cx2 = x2[cid]; cy2 = y2[cid];
            }
            if (cx1 < mx1) mx1 = cx1;
            if (cy1 < my1) my1 = cy1;
            if (cx2 > mx2) mx2 = cx2;
            if (cy2 > my2) my2 = cy2;
        }
        x1[un] = mx1; y1[un] = my1; x2[un] = mx2; y2[un] = my2;
    }

    int split_node(int node, int extra_child, const std::vector<int64_t>& bx1,
                   const std::vector<int64_t>& by1,
                   const std::vector<int64_t>& bx2,
                   const std::vector<int64_t>& by2) {
        auto un = static_cast<size_t>(node);
        int is_lf = is_leaf[un];
        size_t off = un * 16;
        std::array<int, 17> tmp_c{};
        std::array<int64_t, 17> tmp_x1{}, tmp_y1{}, tmp_x2{}, tmp_y2{};
        std::array<int, 17> used{};
        for (size_t i = 0; i < 16; ++i) {
            int cid = children[off + i];
            auto uc = static_cast<size_t>(cid);
            tmp_c[i] = cid;
            if (is_lf) {
                tmp_x1[i] = bx1[uc]; tmp_y1[i] = by1[uc]; tmp_x2[i] = bx2[uc]; tmp_y2[i] = by2[uc];
            } else {
                tmp_x1[i] = x1[uc]; tmp_y1[i] = y1[uc]; tmp_x2[i] = x2[uc]; tmp_y2[i] = y2[uc];
            }
        }
        tmp_c[16] = extra_child;
        {
            auto uc = static_cast<size_t>(extra_child);
            if (is_lf) {
                tmp_x1[16] = bx1[uc]; tmp_y1[16] = by1[uc]; tmp_x2[16] = bx2[uc]; tmp_y2[16] = by2[uc];
            } else {
                tmp_x1[16] = x1[uc]; tmp_y1[16] = y1[uc]; tmp_x2[16] = x2[uc]; tmp_y2[16] = y2[uc];
            }
        }

        size_t s1 = 0;
        size_t s2 = 1;
        int64_t worst_waste = -1000000000000LL;
        for (size_t i = 0; i < 17; ++i) {
            int64_t ai = rect_area(tmp_x1[i], tmp_y1[i], tmp_x2[i], tmp_y2[i]);
            for (size_t j = i + 1; j < 17; ++j) {
                int64_t ux1 = std::min(tmp_x1[i], tmp_x1[j]);
                int64_t uy1 = std::min(tmp_y1[i], tmp_y1[j]);
                int64_t ux2 = std::max(tmp_x2[i], tmp_x2[j]);
                int64_t uy2 = std::max(tmp_y2[i], tmp_y2[j]);
                int64_t aj = rect_area(tmp_x1[j], tmp_y1[j], tmp_x2[j], tmp_y2[j]);
                int64_t waste = rect_area(ux1, uy1, ux2, uy2) - ai - aj;
                if (waste > worst_waste) {
                    worst_waste = waste;
                    s1 = i;
                    s2 = j;
                }
            }
        }

        int new_node = n_nodes++;
        auto unn = static_cast<size_t>(new_node);
        is_leaf[unn] = is_lf;
        parent[unn] = parent[un];
        used[s1] = 1;
        used[s2] = 1;
        children[off] = tmp_c[s1];
        count[un] = 1;
        int64_t g1x1 = tmp_x1[s1], g1y1 = tmp_y1[s1], g1x2 = tmp_x2[s1], g1y2 = tmp_y2[s1];
        size_t noff = unn * 16;
        children[noff] = tmp_c[s2];
        count[unn] = 1;
        int64_t g2x1 = tmp_x1[s2], g2y1 = tmp_y1[s2], g2x2 = tmp_x2[s2], g2y2 = tmp_y2[s2];
        if (!is_lf) {
            parent[static_cast<size_t>(tmp_c[s1])] = node;
            parent[static_cast<size_t>(tmp_c[s2])] = new_node;
        }

        int rem = 15;
        while (rem > 0) {
            int c1 = count[un];
            int c2 = count[unn];
            if (c1 + rem == 4) {
                for (size_t i = 0; i < 17; ++i) {
                    if (!used[i]) {
                        children[off + static_cast<size_t>(count[un]++)] = tmp_c[i];
                        if (!is_lf) parent[static_cast<size_t>(tmp_c[i])] = node;
                        used[i] = 1;
                    }
                }
                break;
            }
            if (c2 + rem == 4) {
                for (size_t i = 0; i < 17; ++i) {
                    if (!used[i]) {
                        children[noff + static_cast<size_t>(count[unn]++)] = tmp_c[i];
                        if (!is_lf) parent[static_cast<size_t>(tmp_c[i])] = new_node;
                        used[i] = 1;
                    }
                }
                break;
            }
            int64_t a1 = rect_area(g1x1, g1y1, g1x2, g1y2);
            int64_t a2 = rect_area(g2x1, g2y1, g2x2, g2y2);
            size_t best_i = 0;
            int best_grp = 1;
            int64_t best_diff = -1;
            for (size_t i = 0; i < 17; ++i) {
                if (!used[i]) {
                    int64_t d1 = rect_area(std::min(tmp_x1[i], g1x1), std::min(tmp_y1[i], g1y1),
                                           std::max(tmp_x2[i], g1x2), std::max(tmp_y2[i], g1y2)) - a1;
                    int64_t d2 = rect_area(std::min(tmp_x1[i], g2x1), std::min(tmp_y1[i], g2y1),
                                           std::max(tmp_x2[i], g2x2), std::max(tmp_y2[i], g2y2)) - a2;
                    int64_t diff = d1 >= d2 ? (d1 - d2) : (d2 - d1);
                    if (diff > best_diff) {
                        best_diff = diff;
                        best_i = i;
                        best_grp = (d1 < d2 || (d1 == d2 && (a1 < a2 || (a1 == a2 && c1 <= c2)))) ? 1 : 2;
                    }
                }
            }
            used[best_i] = 1;
            --rem;
            if (best_grp == 1) {
                children[off + static_cast<size_t>(count[un]++)] = tmp_c[best_i];
                if (!is_lf) parent[static_cast<size_t>(tmp_c[best_i])] = node;
                g1x1 = std::min(g1x1, tmp_x1[best_i]);
                g1y1 = std::min(g1y1, tmp_y1[best_i]);
                g1x2 = std::max(g1x2, tmp_x2[best_i]);
                g1y2 = std::max(g1y2, tmp_y2[best_i]);
            } else {
                children[noff + static_cast<size_t>(count[unn]++)] = tmp_c[best_i];
                if (!is_lf) parent[static_cast<size_t>(tmp_c[best_i])] = new_node;
                g2x1 = std::min(g2x1, tmp_x1[best_i]);
                g2y1 = std::min(g2y1, tmp_y1[best_i]);
                g2x2 = std::max(g2x2, tmp_x2[best_i]);
                g2y2 = std::max(g2y2, tmp_y2[best_i]);
            }
        }
        recompute_bbox(node, bx1, by1, bx2, by2);
        recompute_bbox(new_node, bx1, by1, bx2, by2);
        return new_node;
    }
};

}  // namespace

int main() {
    std::vector<int64_t> bx1(N_BOXES), by1(N_BOXES), bx2(N_BOXES), by2(N_BOXES);
    RTree rt(MAX_NODES);

    int64_t rng = 33445566;
    for (int i = 0; i < N_BOXES; ++i) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t x = rng % 100000;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t y = rng % 100000;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t w = 10 + (rng % 400);
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t h = 10 + (rng % 400);
        auto ui = static_cast<size_t>(i);
        bx1[ui] = x; by1[ui] = y; bx2[ui] = x + w; by2[ui] = y + h;
    }

    for (int bi = 0; bi < N_BOXES; ++bi) {
        auto ubi = static_cast<size_t>(bi);
        int64_t rx1 = bx1[ubi], ry1 = by1[ubi], rx2 = bx2[ubi], ry2 = by2[ubi];
        int cur = rt.root;
        while (!rt.is_leaf[static_cast<size_t>(cur)]) {
            int cnt = rt.count[static_cast<size_t>(cur)];
            size_t off = static_cast<size_t>(cur) * 16;
            int best_c = rt.children[off];
            int64_t best_enl = 9000000000000000LL;
            int64_t best_area = 9000000000000000LL;
            for (int k = 0; k < cnt; ++k) {
                int ch = rt.children[off + static_cast<size_t>(k)];
                auto uch = static_cast<size_t>(ch);
                int64_t ca = rect_area(rt.x1[uch], rt.y1[uch], rt.x2[uch], rt.y2[uch]);
                int64_t enl = rect_area(std::min(rx1, rt.x1[uch]), std::min(ry1, rt.y1[uch]),
                                        std::max(rx2, rt.x2[uch]), std::max(ry2, rt.y2[uch])) - ca;
                if (enl < best_enl || (enl == best_enl && ca < best_area)) {
                    best_enl = enl;
                    best_area = ca;
                    best_c = ch;
                }
            }
            cur = best_c;
        }
        int ins_node = cur;
        int ins_item = bi;
        for (;;) {
            auto uin = static_cast<size_t>(ins_node);
            int cnt = rt.count[uin];
            if (cnt < 16) {
                rt.children[uin * 16 + static_cast<size_t>(cnt)] = ins_item;
                if (!rt.is_leaf[uin]) rt.parent[static_cast<size_t>(ins_item)] = ins_node;
                rt.count[uin] = cnt + 1;
                rt.recompute_bbox(ins_node, bx1, by1, bx2, by2);
                break;
            }
            int sib = rt.split_node(ins_node, ins_item, bx1, by1, bx2, by2);
            int par = rt.parent[uin];
            if (par == -1) {
                int nr = rt.n_nodes++;
                auto unr = static_cast<size_t>(nr);
                rt.is_leaf[unr] = 0;
                rt.count[unr] = 2;
                rt.parent[unr] = -1;
                rt.children[unr * 16] = ins_node;
                rt.children[unr * 16 + 1] = sib;
                rt.parent[uin] = nr;
                rt.parent[static_cast<size_t>(sib)] = nr;
                rt.recompute_bbox(nr, bx1, by1, bx2, by2);
                rt.root = nr;
                break;
            }
            rt.recompute_bbox(par, bx1, by1, bx2, by2);
            ins_node = par;
            ins_item = sib;
        }
        for (int anc = rt.parent[static_cast<size_t>(cur)]; anc != -1;
             anc = rt.parent[static_cast<size_t>(anc)]) {
            rt.recompute_bbox(anc, bx1, by1, bx2, by2);
        }
    }

    std::vector<int> stk(2048);
    int64_t total_hits = 0;
    int64_t ck = 0;
    for (int qi = 0; qi < 6000; ++qi) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t qx1 = rng % 99000;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t qy1 = rng % 99000;
        int64_t qx2 = qx1 + 1200 + ((rng >> 8) % 800);
        int64_t qy2 = qy1 + 1200 + ((rng >> 12) % 800);
        int sp = 1;
        stk[0] = rt.root;
        int64_t hits = 0;
        int64_t h = 0;
        while (sp > 0) {
            int nd = stk[--sp];
            auto und = static_cast<size_t>(nd);
            int cnt = rt.count[und];
            size_t off = und * 16;
            if (rt.is_leaf[und]) {
                for (int k = 0; k < cnt; ++k) {
                    int cid = rt.children[off + static_cast<size_t>(k)];
                    auto uc = static_cast<size_t>(cid);
                    if (bx1[uc] <= qx2 && bx2[uc] >= qx1 && by1[uc] <= qy2 && by2[uc] >= qy1) {
                        ++hits;
                        h = (h + cid + 1) % MOD_V;
                    }
                }
            } else {
                for (int k = 0; k < cnt; ++k) {
                    int ch = rt.children[off + static_cast<size_t>(k)];
                    auto uch = static_cast<size_t>(ch);
                    if (rt.x1[uch] <= qx2 && rt.x2[uch] >= qx1 &&
                        rt.y1[uch] <= qy2 && rt.y2[uch] >= qy1) {
                        stk[static_cast<size_t>(sp++)] = ch;
                    }
                }
            }
        }
        total_hits += hits;
        ck = (ck * 31 + hits * 13 + h) % MOD_V;
    }

    std::vector<int64_t> pq_d(4096);
    std::vector<int> pq_id(4096);
    std::vector<int> pq_leaf(4096);
    for (int qi = 0; qi < 3000; ++qi) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t px = rng % 100000;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int64_t py = rng % 100000;
        int hsz = 1;
        int found_k = 0;
        auto ur = static_cast<size_t>(rt.root);
        pq_d[0] = box_dist_sq(px, py, rt.x1[ur], rt.y1[ur], rt.x2[ur], rt.y2[ur]);
        pq_id[0] = rt.root;
        pq_leaf[0] = 0;
        while (hsz > 0 && found_k < 4) {
            int64_t cd = pq_d[0];
            int cid = pq_id[0];
            int citem = pq_leaf[0];
            --hsz;
            if (hsz > 0) {
                auto uh = static_cast<size_t>(hsz);
                pq_d[0] = pq_d[uh];
                pq_id[0] = pq_id[uh];
                pq_leaf[0] = pq_leaf[uh];
                int p = 0;
                for (;;) {
                    int lch = p * 2 + 1;
                    if (lch >= hsz) break;
                    int sm = lch;
                    int rch = lch + 1;
                    auto usm = static_cast<size_t>(sm);
                    auto ulch = static_cast<size_t>(lch);
                    auto urch = static_cast<size_t>(rch);
                    auto up = static_cast<size_t>(p);
                    if (rch < hsz &&
                        (pq_d[urch] < pq_d[ulch] ||
                         (pq_d[urch] == pq_d[ulch] &&
                          (pq_leaf[urch] > pq_leaf[ulch] ||
                           (pq_leaf[urch] == pq_leaf[ulch] && pq_id[urch] < pq_id[ulch]))))) {
                        sm = rch;
                        usm = urch;
                    }
                    if (pq_d[up] < pq_d[usm] ||
                        (pq_d[up] == pq_d[usm] &&
                         (pq_leaf[up] > pq_leaf[usm] ||
                          (pq_leaf[up] == pq_leaf[usm] && pq_id[up] <= pq_id[usm])))) {
                        break;
                    }
                    std::swap(pq_d[up], pq_d[usm]);
                    std::swap(pq_id[up], pq_id[usm]);
                    std::swap(pq_leaf[up], pq_leaf[usm]);
                    p = sm;
                }
            }
            if (citem) {
                ++found_k;
                ++total_hits;
                ck = (ck * 31 + cid + (cd & 65535)) % MOD_V;
            } else {
                auto ucid = static_cast<size_t>(cid);
                int cnt = rt.count[ucid];
                size_t off = ucid * 16;
                int is_lf = rt.is_leaf[ucid];
                for (int k = 0; k < cnt; ++k) {
                    int ch = rt.children[off + static_cast<size_t>(k)];
                    auto uch = static_cast<size_t>(ch);
                    int64_t nd = is_lf ? box_dist_sq(px, py, bx1[uch], by1[uch], bx2[uch], by2[uch])
                                       : box_dist_sq(px, py, rt.x1[uch], rt.y1[uch], rt.x2[uch], rt.y2[uch]);
                    int cp = hsz++;
                    auto ucp = static_cast<size_t>(cp);
                    pq_d[ucp] = nd;
                    pq_id[ucp] = ch;
                    pq_leaf[ucp] = is_lf;
                    while (cp > 0) {
                        int par = (cp - 1) / 2;
                        auto upar = static_cast<size_t>(par);
                        ucp = static_cast<size_t>(cp);
                        if (pq_d[upar] < pq_d[ucp] ||
                            (pq_d[upar] == pq_d[ucp] &&
                             (pq_leaf[upar] > pq_leaf[ucp] ||
                              (pq_leaf[upar] == pq_leaf[ucp] && pq_id[upar] <= pq_id[ucp])))) {
                            break;
                        }
                        std::swap(pq_d[upar], pq_d[ucp]);
                        std::swap(pq_id[upar], pq_id[ucp]);
                        std::swap(pq_leaf[upar], pq_leaf[ucp]);
                        cp = par;
                    }
                }
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_hits),
                static_cast<long long>(ck));
    return 0;
}
