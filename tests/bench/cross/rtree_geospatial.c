#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef struct {
    int32_t *is_leaf;
    int32_t *count;
    int32_t *parent;
    int64_t *x1, *y1, *x2, *y2;
    int32_t *children;
    int n_nodes;
    int root;
} RTree;

static inline int64_t rect_area(int64_t ax1, int64_t ay1, int64_t ax2, int64_t ay2) {
    return (ax2 - ax1) * (ay2 - ay1);
}

static void recompute_bbox(RTree *rt, int node, const int64_t *bx1, const int64_t *by1, const int64_t *bx2, const int64_t *by2) {
    int cnt = rt->count[node];
    if (cnt == 0) return;
    int off = node * 16;
    int is_lf = rt->is_leaf[node];
    int64_t mx1 = 2000000000, my1 = 2000000000, mx2 = -2000000000, my2 = -2000000000;
    for (int i = 0; i < cnt; i++) {
        int cid = rt->children[off + i];
        int64_t cx1, cy1, cx2, cy2;
        if (is_lf) {
            cx1 = bx1[cid]; cy1 = by1[cid]; cx2 = bx2[cid]; cy2 = by2[cid];
        } else {
            cx1 = rt->x1[cid]; cy1 = rt->y1[cid]; cx2 = rt->x2[cid]; cy2 = rt->y2[cid];
        }
        if (cx1 < mx1) mx1 = cx1;
        if (cy1 < my1) my1 = cy1;
        if (cx2 > mx2) mx2 = cx2;
        if (cy2 > my2) my2 = cy2;
    }
    rt->x1[node] = mx1; rt->y1[node] = my1; rt->x2[node] = mx2; rt->y2[node] = my2;
}

static int split_node(RTree *rt, int node, int extra_child, const int64_t *bx1, const int64_t *by1, const int64_t *bx2, const int64_t *by2) {
    int is_lf = rt->is_leaf[node];
    int off = node * 16;
    int tmp_c[17];
    int64_t tmp_x1[17], tmp_y1[17], tmp_x2[17], tmp_y2[17];
    int used[17];
    for (int i = 0; i < 16; i++) {
        int cid = rt->children[off + i];
        tmp_c[i] = cid;
        if (is_lf) {
            tmp_x1[i] = bx1[cid]; tmp_y1[i] = by1[cid]; tmp_x2[i] = bx2[cid]; tmp_y2[i] = by2[cid];
        } else {
            tmp_x1[i] = rt->x1[cid]; tmp_y1[i] = rt->y1[cid]; tmp_x2[i] = rt->x2[cid]; tmp_y2[i] = rt->y2[cid];
        }
        used[i] = 0;
    }
    tmp_c[16] = extra_child;
    if (is_lf) {
        tmp_x1[16] = bx1[extra_child]; tmp_y1[16] = by1[extra_child]; tmp_x2[16] = bx2[extra_child]; tmp_y2[16] = by2[extra_child];
    } else {
        tmp_x1[16] = rt->x1[extra_child]; tmp_y1[16] = rt->y1[extra_child]; tmp_x2[16] = rt->x2[extra_child]; tmp_y2[16] = rt->y2[extra_child];
    }
    used[16] = 0;

    int s1 = 0, s2 = 1;
    int64_t worst_waste = -1000000000000LL;
    for (int i = 0; i < 17; i++) {
        int64_t ai = rect_area(tmp_x1[i], tmp_y1[i], tmp_x2[i], tmp_y2[i]);
        for (int j = i + 1; j < 17; j++) {
            int64_t ux1 = tmp_x1[i] < tmp_x1[j] ? tmp_x1[i] : tmp_x1[j];
            int64_t uy1 = tmp_y1[i] < tmp_y1[j] ? tmp_y1[i] : tmp_y1[j];
            int64_t ux2 = tmp_x2[i] > tmp_x2[j] ? tmp_x2[i] : tmp_x2[j];
            int64_t uy2 = tmp_y2[i] > tmp_y2[j] ? tmp_y2[i] : tmp_y2[j];
            int64_t aj = rect_area(tmp_x1[j], tmp_y1[j], tmp_x2[j], tmp_y2[j]);
            int64_t waste = rect_area(ux1, uy1, ux2, uy2) - ai - aj;
            if (waste > worst_waste) { worst_waste = waste; s1 = i; s2 = j; }
        }
    }

    int new_node = rt->n_nodes++;
    rt->is_leaf[new_node] = is_lf;
    rt->parent[new_node] = rt->parent[node];
    used[s1] = 1; used[s2] = 1;
    rt->children[off] = tmp_c[s1];
    rt->count[node] = 1;
    int64_t g1x1 = tmp_x1[s1], g1y1 = tmp_y1[s1], g1x2 = tmp_x2[s1], g1y2 = tmp_y2[s1];
    int noff = new_node * 16;
    rt->children[noff] = tmp_c[s2];
    rt->count[new_node] = 1;
    int64_t g2x1 = tmp_x1[s2], g2y1 = tmp_y1[s2], g2x2 = tmp_x2[s2], g2y2 = tmp_y2[s2];
    if (!is_lf) { rt->parent[tmp_c[s1]] = node; rt->parent[tmp_c[s2]] = new_node; }

    int rem = 15;
    while (rem > 0) {
        int c1 = rt->count[node], c2 = rt->count[new_node];
        if (c1 + rem == 4) {
            for (int i = 0; i < 17; i++) if (!used[i]) {
                rt->children[off + rt->count[node]++] = tmp_c[i];
                if (!is_lf) rt->parent[tmp_c[i]] = node;
                used[i] = 1;
            }
            break;
        }
        if (c2 + rem == 4) {
            for (int i = 0; i < 17; i++) if (!used[i]) {
                rt->children[noff + rt->count[new_node]++] = tmp_c[i];
                if (!is_lf) rt->parent[tmp_c[i]] = new_node;
                used[i] = 1;
            }
            break;
        }
        int64_t a1 = rect_area(g1x1, g1y1, g1x2, g1y2), a2 = rect_area(g2x1, g2y1, g2x2, g2y2);
        int best_i = -1, best_grp = 1;
        int64_t best_diff = -1;
        for (int i = 0; i < 17; i++) if (!used[i]) {
            int64_t nx1 = tmp_x1[i] < g1x1 ? tmp_x1[i] : g1x1;
            int64_t ny1 = tmp_y1[i] < g1y1 ? tmp_y1[i] : g1y1;
            int64_t nx2 = tmp_x2[i] > g1x2 ? tmp_x2[i] : g1x2;
            int64_t ny2 = tmp_y2[i] > g1y2 ? tmp_y2[i] : g1y2;
            int64_t d1 = rect_area(nx1, ny1, nx2, ny2) - a1;
            int64_t mx1 = tmp_x1[i] < g2x1 ? tmp_x1[i] : g2x1;
            int64_t my1 = tmp_y1[i] < g2y1 ? tmp_y1[i] : g2y1;
            int64_t mx2 = tmp_x2[i] > g2x2 ? tmp_x2[i] : g2x2;
            int64_t my2 = tmp_y2[i] > g2y2 ? tmp_y2[i] : g2y2;
            int64_t d2 = rect_area(mx1, my1, mx2, my2) - a2;
            int64_t diff = d1 - d2; if (diff < 0) diff = -diff;
            if (diff > best_diff) {
                best_diff = diff; best_i = i;
                best_grp = (d1 < d2 || (d1 == d2 && (a1 < a2 || (a1 == a2 && c1 <= c2)))) ? 1 : 2;
            }
        }
        used[best_i] = 1; rem--;
        if (best_grp == 1) {
            rt->children[off + rt->count[node]++] = tmp_c[best_i];
            if (!is_lf) rt->parent[tmp_c[best_i]] = node;
            if (tmp_x1[best_i] < g1x1) g1x1 = tmp_x1[best_i];
            if (tmp_y1[best_i] < g1y1) g1y1 = tmp_y1[best_i];
            if (tmp_x2[best_i] > g1x2) g1x2 = tmp_x2[best_i];
            if (tmp_y2[best_i] > g1y2) g1y2 = tmp_y2[best_i];
        } else {
            rt->children[noff + rt->count[new_node]++] = tmp_c[best_i];
            if (!is_lf) rt->parent[tmp_c[best_i]] = new_node;
            if (tmp_x1[best_i] < g2x1) g2x1 = tmp_x1[best_i];
            if (tmp_y1[best_i] < g2y1) g2y1 = tmp_y1[best_i];
            if (tmp_x2[best_i] > g2x2) g2x2 = tmp_x2[best_i];
            if (tmp_y2[best_i] > g2y2) g2y2 = tmp_y2[best_i];
        }
    }
    recompute_bbox(rt, node, bx1, by1, bx2, by2);
    recompute_bbox(rt, new_node, bx1, by1, bx2, by2);
    return new_node;
}

static inline int64_t box_dist_sq(int64_t px, int64_t py, int64_t ax1, int64_t ay1, int64_t ax2, int64_t ay2) {
    int64_t dx = px < ax1 ? ax1 - px : (px > ax2 ? px - ax2 : 0);
    int64_t dy = py < ay1 ? ay1 - py : (py > ay2 ? py - ay2 : 0);
    return dx * dx + dy * dy;
}

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n_boxes = 10000, max_nodes = 4096;

    int64_t *bx1 = (int64_t *)malloc((size_t)n_boxes * sizeof(int64_t));
    int64_t *by1 = (int64_t *)malloc((size_t)n_boxes * sizeof(int64_t));
    int64_t *bx2 = (int64_t *)malloc((size_t)n_boxes * sizeof(int64_t));
    int64_t *by2 = (int64_t *)malloc((size_t)n_boxes * sizeof(int64_t));

    RTree rt;
    rt.is_leaf = (int32_t *)calloc((size_t)max_nodes, sizeof(int32_t));
    rt.count = (int32_t *)calloc((size_t)max_nodes, sizeof(int32_t));
    rt.parent = (int32_t *)malloc((size_t)max_nodes * sizeof(int32_t));
    rt.x1 = (int64_t *)calloc((size_t)max_nodes, sizeof(int64_t));
    rt.y1 = (int64_t *)calloc((size_t)max_nodes, sizeof(int64_t));
    rt.x2 = (int64_t *)calloc((size_t)max_nodes, sizeof(int64_t));
    rt.y2 = (int64_t *)calloc((size_t)max_nodes, sizeof(int64_t));
    rt.children = (int32_t *)malloc((size_t)max_nodes * 16 * sizeof(int32_t));
    for (int i = 0; i < max_nodes; i++) rt.parent[i] = -1;
    for (int i = 0; i < max_nodes * 16; i++) rt.children[i] = -1;
    rt.is_leaf[0] = 1;
    rt.n_nodes = 1;
    rt.root = 0;

    int64_t rng = 33445566;
    for (int i = 0; i < n_boxes; i++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t x = rng % 100000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t y = rng % 100000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t w = 10 + (rng % 400);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t h = 10 + (rng % 400);
        bx1[i] = x; by1[i] = y; bx2[i] = x + w; by2[i] = y + h;
    }

    for (int bi = 0; bi < n_boxes; bi++) {
        int64_t rx1 = bx1[bi], ry1 = by1[bi], rx2 = bx2[bi], ry2 = by2[bi];
        int cur = rt.root;
        while (!rt.is_leaf[cur]) {
            int cnt = rt.count[cur], off = cur * 16, best_c = rt.children[off];
            int64_t best_enl = 9000000000000000LL, best_area = 9000000000000000LL;
            for (int k = 0; k < cnt; k++) {
                int ch = rt.children[off + k];
                int64_t ca = rect_area(rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch]);
                int64_t ux1 = rx1 < rt.x1[ch] ? rx1 : rt.x1[ch];
                int64_t uy1 = ry1 < rt.y1[ch] ? ry1 : rt.y1[ch];
                int64_t ux2 = rx2 > rt.x2[ch] ? rx2 : rt.x2[ch];
                int64_t uy2 = ry2 > rt.y2[ch] ? ry2 : rt.y2[ch];
                int64_t enl = rect_area(ux1, uy1, ux2, uy2) - ca;
                if (enl < best_enl || (enl == best_enl && ca < best_area)) {
                    best_enl = enl; best_area = ca; best_c = ch;
                }
            }
            cur = best_c;
        }
        int ins_node = cur, ins_item = bi;
        for (;;) {
            int cnt = rt.count[ins_node];
            if (cnt < 16) {
                rt.children[ins_node * 16 + cnt] = ins_item;
                if (!rt.is_leaf[ins_node]) rt.parent[ins_item] = ins_node;
                rt.count[ins_node] = cnt + 1;
                recompute_bbox(&rt, ins_node, bx1, by1, bx2, by2);
                break;
            }
            int sib = split_node(&rt, ins_node, ins_item, bx1, by1, bx2, by2);
            int par = rt.parent[ins_node];
            if (par == -1) {
                int nr = rt.n_nodes++;
                rt.is_leaf[nr] = 0; rt.count[nr] = 2; rt.parent[nr] = -1;
                rt.children[nr * 16] = ins_node; rt.children[nr * 16 + 1] = sib;
                rt.parent[ins_node] = nr; rt.parent[sib] = nr;
                recompute_bbox(&rt, nr, bx1, by1, bx2, by2);
                rt.root = nr;
                break;
            }
            recompute_bbox(&rt, par, bx1, by1, bx2, by2);
            ins_node = par; ins_item = sib;
        }
        for (int anc = rt.parent[cur]; anc != -1; anc = rt.parent[anc]) {
            recompute_bbox(&rt, anc, bx1, by1, bx2, by2);
        }
    }

    int *stk = (int *)malloc(2048 * sizeof(int));
    int64_t total_hits = 0, ck = 0;
    for (int qi = 0; qi < 6000; qi++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t qx1 = rng % 99000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t qy1 = rng % 99000;
        int64_t qx2 = qx1 + 1200 + ((rng >> 8) % 800);
        int64_t qy2 = qy1 + 1200 + ((rng >> 12) % 800);
        int sp = 1; stk[0] = rt.root;
        int64_t hits = 0, h = 0;
        while (sp > 0) {
            int nd = stk[--sp], cnt = rt.count[nd], off = nd * 16;
            if (rt.is_leaf[nd]) {
                for (int k = 0; k < cnt; k++) {
                    int cid = rt.children[off + k];
                    if (bx1[cid] <= qx2 && bx2[cid] >= qx1 && by1[cid] <= qy2 && by2[cid] >= qy1) {
                        hits++; h = (h + cid + 1) % mod_v;
                    }
                }
            } else {
                for (int k = 0; k < cnt; k++) {
                    int ch = rt.children[off + k];
                    if (rt.x1[ch] <= qx2 && rt.x2[ch] >= qx1 && rt.y1[ch] <= qy2 && rt.y2[ch] >= qy1) {
                        stk[sp++] = ch;
                    }
                }
            }
        }
        total_hits += hits;
        ck = (ck * 31 + hits * 13 + h) % mod_v;
    }

    int64_t *pq_d = (int64_t *)malloc(4096 * sizeof(int64_t));
    int *pq_id = (int *)malloc(4096 * sizeof(int));
    int *pq_leaf = (int *)malloc(4096 * sizeof(int));
    for (int qi = 0; qi < 3000; qi++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t px = rng % 100000;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t py = rng % 100000;
        int hsz = 1, found_k = 0;
        pq_d[0] = box_dist_sq(px, py, rt.x1[rt.root], rt.y1[rt.root], rt.x2[rt.root], rt.y2[rt.root]);
        pq_id[0] = rt.root; pq_leaf[0] = 0;
        while (hsz > 0 && found_k < 4) {
            int64_t cd = pq_d[0]; int cid = pq_id[0], citem = pq_leaf[0];
            hsz--;
            if (hsz > 0) {
                pq_d[0] = pq_d[hsz]; pq_id[0] = pq_id[hsz]; pq_leaf[0] = pq_leaf[hsz];
                int p = 0;
                for (;;) {
                    int lch = p * 2 + 1;
                    if (lch >= hsz) break;
                    int sm = lch, rch = lch + 1;
                    if (rch < hsz && (pq_d[rch] < pq_d[lch] || (pq_d[rch] == pq_d[lch] && (pq_leaf[rch] > pq_leaf[lch] || (pq_leaf[rch] == pq_leaf[lch] && pq_id[rch] < pq_id[lch]))))) sm = rch;
                    if (pq_d[p] < pq_d[sm] || (pq_d[p] == pq_d[sm] && (pq_leaf[p] > pq_leaf[sm] || (pq_leaf[p] == pq_leaf[sm] && pq_id[p] <= pq_id[sm])))) break;
                    int64_t td = pq_d[p]; int ti = pq_id[p], tl = pq_leaf[p];
                    pq_d[p] = pq_d[sm]; pq_id[p] = pq_id[sm]; pq_leaf[p] = pq_leaf[sm];
                    pq_d[sm] = td; pq_id[sm] = ti; pq_leaf[sm] = tl;
                    p = sm;
                }
            }
            if (citem) {
                found_k++; total_hits++;
                ck = (ck * 31 + cid + (cd & 65535)) % mod_v;
            } else {
                int cnt = rt.count[cid], off = cid * 16, is_lf = rt.is_leaf[cid];
                for (int k = 0; k < cnt; k++) {
                    int ch = rt.children[off + k];
                    int64_t nd = is_lf ? box_dist_sq(px, py, bx1[ch], by1[ch], bx2[ch], by2[ch])
                                       : box_dist_sq(px, py, rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch]);
                    int cp = hsz++;
                    pq_d[cp] = nd; pq_id[cp] = ch; pq_leaf[cp] = is_lf;
                    while (cp > 0) {
                        int par = (cp - 1) / 2;
                        if (pq_d[par] < pq_d[cp] || (pq_d[par] == pq_d[cp] && (pq_leaf[par] > pq_leaf[cp] || (pq_leaf[par] == pq_leaf[cp] && pq_id[par] <= pq_id[cp])))) break;
                        int64_t td = pq_d[par]; int ti = pq_id[par], tl = pq_leaf[par];
                        pq_d[par] = pq_d[cp]; pq_id[par] = pq_id[cp]; pq_leaf[par] = pq_leaf[cp];
                        pq_d[cp] = td; pq_id[cp] = ti; pq_leaf[cp] = tl;
                        cp = par;
                    }
                }
            }
        }
    }
    printf("%" PRId64 "\n%" PRId64 "\n", total_hits, ck);
    free(bx1); free(by1); free(bx2); free(by2);
    free(rt.is_leaf); free(rt.count); free(rt.parent); free(rt.x1); free(rt.y1); free(rt.x2); free(rt.y2); free(rt.children);
    free(stk); free(pq_d); free(pq_id); free(pq_leaf);
    return 0;
}
