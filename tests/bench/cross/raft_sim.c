#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define N_NODES 5
#define MAX_LOG 32768
#define Q_CAP 128

static int m_type[Q_CAP], m_src[Q_CAP], m_dst[Q_CAP], m_term[Q_CAP];
static int m_a[Q_CAP], m_b[Q_CAP], m_c[Q_CAP], m_e[Q_CAP], m_deliver[Q_CAP];
static int64_t m_d[Q_CAP];

static inline void enqueue_msg(int mt, int src, int dst, int mterm, int ma, int mb, int mc, int64_t md, int me, int del) {
    for (int s = 0; s < Q_CAP; s++) {
        if (m_deliver[s] == -1) {
            m_type[s] = mt; m_src[s] = src; m_dst[s] = dst; m_term[s] = mterm;
            m_a[s] = ma; m_b[s] = mb; m_c[s] = mc; m_d[s] = md; m_e[s] = me; m_deliver[s] = del;
            return;
        }
    }
}

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n_ticks = 24000;
    int role[N_NODES] = {0}, term[N_NODES] = {0}, voted_for[N_NODES], votes_got[N_NODES] = {0};
    int elec_timer[N_NODES], commit_idx[N_NODES] = {0}, last_applied[N_NODES] = {0}, log_len[N_NODES], isolated[N_NODES];
    for (int i = 0; i < N_NODES; i++) { voted_for[i] = -1; elec_timer[i] = 5 + i * 3; log_len[i] = 1; }
    for (int i = 0; i < Q_CAP; i++) m_deliver[i] = -1;

    int *log_term = (int *)calloc((size_t)(N_NODES * MAX_LOG), sizeof(int));
    int64_t *log_cmd = (int64_t *)calloc((size_t)(N_NODES * MAX_LOG), sizeof(int64_t));
    int next_idx[N_NODES * N_NODES], match_idx[N_NODES * N_NODES];
    for (int i = 0; i < N_NODES * N_NODES; i++) { next_idx[i] = 1; match_idx[i] = 0; }
    int64_t kv[N_NODES * 64] = {0};

    int64_t rng = 718293045, total_committed = 0, ck = 0;
    int cur_leader = -1;

    for (int tick = 0; tick < n_ticks; tick++) {
        for (int ni = 0; ni < N_NODES; ni++) isolated[ni] = 0;
        if ((tick % 500) >= 220 && (tick % 500) < 280) {
            int epoch = tick / 500, bad1 = (epoch * 2) % N_NODES;
            isolated[bad1] = 1;
            if ((epoch & 1) == 0) isolated[(bad1 + 1) % N_NODES] = 1;
        }
        if (cur_leader != -1 && role[cur_leader] == 2 && isolated[cur_leader] == 0) {
            if (log_len[cur_leader] - commit_idx[cur_leader] < 16 && log_len[cur_leader] < MAX_LOG - 2) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                int64_t op = rng % 3, key = (rng >> 8) & 63, val = 1 + ((rng >> 14) % 997);
                int idx = log_len[cur_leader];
                int off = cur_leader * MAX_LOG + idx;
                log_term[off] = term[cur_leader];
                log_cmd[off] = op * 640000 + key * 10000 + val;
                log_len[cur_leader] = idx + 1;
                match_idx[cur_leader * N_NODES + cur_leader] = idx;
            }
        }
        for (int qi = 0; qi < Q_CAP; qi++) {
            if (m_deliver[qi] != -1 && m_deliver[qi] <= tick) {
                int mt = m_type[qi], src = m_src[qi], dst = m_dst[qi], mterm = m_term[qi];
                int ma = m_a[qi], mb = m_b[qi], mc = m_c[qi], me = m_e[qi];
                int64_t md = m_d[qi];
                m_deliver[qi] = -1;
                if (!isolated[src] && !isolated[dst]) {
                    if (mterm > term[dst]) {
                        term[dst] = mterm; role[dst] = 0; voted_for[dst] = -1;
                        if (dst == cur_leader) cur_leader = -1;
                    }
                    if (mt == 0) {
                        int my_li = log_len[dst] - 1, my_lt = log_term[dst * MAX_LOG + my_li];
                        int up = (mb > my_lt) || (mb == my_lt && ma >= my_li);
                        int granted = 0;
                        if (mterm >= term[dst] && (voted_for[dst] == -1 || voted_for[dst] == src) && up) {
                            voted_for[dst] = src; elec_timer[dst] = 18 + ((dst * 3 + (tick & 7)) % 7); granted = 1;
                        }
                        enqueue_msg(1, dst, src, term[dst], granted, 0, 0, 0, 0, tick + 1);
                    } else if (mt == 1) {
                        if (role[dst] == 1 && mterm == term[dst] && ma == 1) {
                            if (++votes_got[dst] >= 3) {
                                role[dst] = 2; cur_leader = dst;
                                for (int p = 0; p < N_NODES; p++) {
                                    next_idx[dst * N_NODES + p] = log_len[dst];
                                    match_idx[dst * N_NODES + p] = (p == dst) ? log_len[dst] - 1 : 0;
                                }
                            }
                        }
                    } else if (mt == 2) {
                        int ok = 0, ack_idx = log_len[dst] - 1;
                        if (mterm >= term[dst]) {
                            role[dst] = 0; elec_timer[dst] = 12 + ((dst * 5 + (tick & 7)) % 8);
                            if (ma < log_len[dst] && log_term[dst * MAX_LOG + ma] == mb) {
                                ok = 1;
                                if (mc > 0) {
                                    int ni_idx = ma + 1;
                                    if (ni_idx < MAX_LOG) {
                                        log_term[dst * MAX_LOG + ni_idx] = mc; log_cmd[dst * MAX_LOG + ni_idx] = md;
                                        log_len[dst] = ni_idx + 1;
                                    }
                                    ack_idx = ma + 1;
                                } else { ack_idx = ma; }
                                int new_c = me < log_len[dst] - 1 ? me : log_len[dst] - 1;
                                if (new_c > commit_idx[dst]) commit_idx[dst] = new_c;
                            } else if (ma < log_len[dst]) { ack_idx = ma; }
                        }
                        enqueue_msg(3, dst, src, term[dst], ok, ack_idx, 0, 0, 0, tick + 1);
                    } else {
                        if (role[dst] == 2 && mterm == term[dst]) {
                            int idx_p = dst * N_NODES + src;
                            if (ma == 1) {
                                if (mb > match_idx[idx_p]) match_idx[idx_p] = mb;
                                if (mb + 1 > next_idx[idx_p]) next_idx[idx_p] = mb + 1;
                                for (int nn = log_len[dst] - 1; nn > commit_idx[dst]; nn--) {
                                    if (log_term[dst * MAX_LOG + nn] == term[dst]) {
                                        int cnt = 0;
                                        for (int p = 0; p < N_NODES; p++) if (match_idx[dst * N_NODES + p] >= nn) cnt++;
                                        if (cnt >= 3) { commit_idx[dst] = nn; break; }
                                    }
                                }
                            } else {
                                if (mb > 0 && mb < next_idx[idx_p]) next_idx[idx_p] = mb;
                                else if (next_idx[idx_p] > 1) next_idx[idx_p]--;
                            }
                        }
                    }
                }
            }
        }
        for (int nd = 0; nd < N_NODES; nd++) {
            if (role[nd] == 2) {
                for (int p = 0; p < N_NODES; p++) if (p != nd) {
                    int nx = next_idx[nd * N_NODES + p], pi = nx - 1, pt = log_term[nd * MAX_LOG + pi];
                    int et = (nx < log_len[nd]) ? log_term[nd * MAX_LOG + nx] : 0;
                    int64_t ec = (nx < log_len[nd]) ? log_cmd[nd * MAX_LOG + nx] : 0;
                    enqueue_msg(2, nd, p, term[nd], pi, pt, et, ec, commit_idx[nd], tick + 1);
                }
            } else {
                if (--elec_timer[nd] <= 0) {
                    term[nd]++; role[nd] = 1; voted_for[nd] = nd; votes_got[nd] = 1;
                    elec_timer[nd] = 25 + ((nd * 5 + (tick & 7)) % 9);
                    int li = log_len[nd] - 1, lt = log_term[nd * MAX_LOG + li];
                    for (int p = 0; p < N_NODES; p++) if (p != nd) {
                        enqueue_msg(0, nd, p, term[nd], li, lt, 0, 0, 0, tick + 1);
                    }
                }
            }
            while (last_applied[nd] < commit_idx[nd]) {
                int ai = ++last_applied[nd];
                int64_t cmd = log_cmd[nd * MAX_LOG + ai];
                int64_t op = cmd / 640000, rem = cmd % 640000, key = rem / 10000, val = rem % 10000;
                int kidx = nd * 64 + (int)key;
                if (op == 0) kv[kidx] = val;
                else if (op == 1) kv[kidx] = (kv[kidx] + val) % 1000000;
                else kv[kidx] ^= val;
                total_committed++;
                ck = (ck * 31 + nd * 7 + ai + kv[kidx]) % mod_v;
            }
        }
    }
    printf("%" PRId64 "\n%" PRId64 "\n", total_committed, ck);
    free(log_term); free(log_cmd);
    return 0;
}
