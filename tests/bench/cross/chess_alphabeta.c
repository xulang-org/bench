#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

typedef struct {
    int board[64];
    int64_t zob[13 * 64];
    int64_t tt_key[16384];
    int tt_val[16384], tt_depth[16384], tt_flag[16384], tt_move[16384];
    int mv_buf[16 * 128];
    int pval[7];
    int64_t nodes, hash;
} ChessState;

static const int k_dr[8] = {-2, -2, -1, -1, 1, 1, 2, 2};
static const int k_df[8] = {-1, 1, -2, 2, -2, 2, -1, 1};
static const int s_dr[8] = {-1, 1, 0, 0, -1, -1, 1, 1};
static const int s_df[8] = {0, 0, -1, 1, -1, 1, -1, 1};

static int eval_board(const ChessState *cs, int stm) {
    int sc = 0;
    for (int sq = 0; sq < 64; sq++) {
        int p = cs->board[sq];
        if (p) {
            int r = sq >> 3, f = sq & 7;
            int cr = r > 3 ? 7 - r : r, cf = f > 3 ? 7 - f : f;
            int center = (cr + cf) * 4;
            if (p > 0) {
                sc += cs->pval[p] + center;
                if (p == 1) sc += (7 - r) * 5;
            } else {
                int ap = -p;
                sc -= cs->pval[ap] + center;
                if (ap == 1) sc -= r * 5;
            }
        }
    }
    return sc * stm;
}

static int gen_moves(ChessState *cs, int ply, int stm, int caps_only, int tt_mv) {
    int base = ply * 128, cnt = 0;
    for (int sq = 0; sq < 64; sq++) {
        int p = cs->board[sq];
        if ((stm == 1 && p > 0) || (stm == -1 && p < 0)) {
            int ap = p * stm, r = sq >> 3, f = sq & 7;
            if (ap == 1) {
                int dr = (stm == 1) ? -1 : 1, nr = r + dr;
                if (nr >= 0 && nr < 8) {
                    if (!caps_only) {
                        int tsq = nr * 8 + f;
                        if (cs->board[tsq] == 0) {
                            int sc = (nr == 0 || nr == 7) ? 800 : 10, mv = (sq << 6) | tsq;
                            if (mv == tt_mv) sc += 10000;
                            cs->mv_buf[base + cnt++] = (sc << 16) | mv;
                            if ((stm == 1 && r == 6) || (stm == -1 && r == 1)) {
                                int tsq2 = (r + dr * 2) * 8 + f;
                                if (cs->board[tsq2] == 0) {
                                    int mv2 = (sq << 6) | tsq2, sc2 = 15 + (mv2 == tt_mv ? 10000 : 0);
                                    cs->mv_buf[base + cnt++] = (sc2 << 16) | mv2;
                                }
                            }
                        }
                    }
                    for (int df = -1; df <= 1; df += 2) {
                        int nf = f + df;
                        if (nf >= 0 && nf < 8) {
                            int tsq = nr * 8 + nf, tp = cs->board[tsq];
                            if (tp * stm < 0) {
                                int mv = (sq << 6) | tsq, sc = 1000 + cs->pval[-tp * stm] - 10 + (mv == tt_mv ? 10000 : 0);
                                cs->mv_buf[base + cnt++] = (sc << 16) | mv;
                            }
                        }
                    }
                }
            } else if (ap == 2) {
                for (int k = 0; k < 8; k++) {
                    int nr = r + k_dr[k], nf = f + k_df[k];
                    if (nr >= 0 && nr < 8 && nf >= 0 && nf < 8) {
                        int tsq = nr * 8 + nf, tp = cs->board[tsq], mv = (sq << 6) | tsq;
                        if (tp == 0 && !caps_only) {
                            cs->mv_buf[base + cnt++] = ((25 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                        } else if (tp * stm < 0) {
                            cs->mv_buf[base + cnt++] = ((1000 + cs->pval[-tp * stm] - 32 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                        }
                    }
                }
            } else if (ap == 6) {
                for (int dr = -1; dr <= 1; dr++) for (int df = -1; df <= 1; df++) if (dr || df) {
                    int nr = r + dr, nf = f + df;
                    if (nr >= 0 && nr < 8 && nf >= 0 && nf < 8) {
                        int tsq = nr * 8 + nf, tp = cs->board[tsq], mv = (sq << 6) | tsq;
                        if (tp == 0 && !caps_only) {
                            cs->mv_buf[base + cnt++] = ((5 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                        } else if (tp * stm < 0) {
                            cs->mv_buf[base + cnt++] = ((1000 + cs->pval[-tp * stm] - 200 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                        }
                    }
                }
            } else {
                int d_beg = (ap == 3) ? 4 : 0, d_end = (ap == 4) ? 4 : 8;
                for (int d = d_beg; d < d_end; d++) {
                    int dr = s_dr[d], df = s_df[d], nr = r + dr, nf = f + df;
                    while (nr >= 0 && nr < 8 && nf >= 0 && nf < 8) {
                        int tsq = nr * 8 + nf, tp = cs->board[tsq], mv = (sq << 6) | tsq;
                        if (tp == 0) {
                            if (!caps_only) cs->mv_buf[base + cnt++] = ((20 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                            nr += dr; nf += df;
                        } else {
                            if (tp * stm < 0) {
                                cs->mv_buf[base + cnt++] = ((1000 + cs->pval[-tp * stm] - ap * 10 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                            }
                            break;
                        }
                    }
                }
            }
        }
    }
    return cnt;
}

static int qsearch(ChessState *cs, int ply, int alpha, int beta, int stm) {
    cs->nodes++;
    int stand_pat = eval_board(cs, stm);
    if (stand_pat >= beta) return beta;
    if (stand_pat > alpha) alpha = stand_pat;
    if (ply >= 12) return alpha;
    int cnt = gen_moves(cs, ply, stm, 1, 0), base = ply * 128;
    for (int i = 0; i < cnt; i++) {
        int best_j = i, best_s = cs->mv_buf[base + i];
        for (int j = i + 1; j < cnt; j++) {
            if (cs->mv_buf[base + j] > best_s) { best_s = cs->mv_buf[base + j]; best_j = j; }
        }
        cs->mv_buf[base + best_j] = cs->mv_buf[base + i];
        cs->mv_buf[base + i] = best_s;
        int mv = best_s & 4095, from_sq = mv >> 6, to_sq = mv & 63;
        int mover = cs->board[from_sq], cap = cs->board[to_sq];
        if (cap == 6 || cap == -6) return 19000 - ply;
        int64_t old_h = cs->hash;
        int new_p = ((mover == 1 && (to_sq >> 3) == 0) || (mover == -1 && (to_sq >> 3) == 7)) ? 5 * stm : mover;
        cs->board[from_sq] = 0; cs->board[to_sq] = new_p;
        cs->hash = old_h ^ cs->zob[(mover + 6) * 64 + from_sq] ^ cs->zob[(cap + 6) * 64 + to_sq] ^ cs->zob[(new_p + 6) * 64 + to_sq];
        int score = -qsearch(cs, ply + 1, -beta, -alpha, -stm);
        cs->board[from_sq] = mover; cs->board[to_sq] = cap; cs->hash = old_h;
        if (score >= beta) return beta;
        if (score > alpha) alpha = score;
    }
    return alpha;
}

static int alphabeta(ChessState *cs, int ply, int depth, int alpha, int beta, int stm) {
    if (depth <= 0) return qsearch(cs, ply, alpha, beta, stm);
    cs->nodes++;
    int orig_alpha = alpha;
    int64_t key = cs->hash ^ (stm + 2), idx = key & 16383;
    int tt_mv = 0;
    if (cs->tt_flag[idx] != 0 && cs->tt_key[idx] == key) {
        tt_mv = cs->tt_move[idx];
        if (cs->tt_depth[idx] >= depth) {
            int tv = cs->tt_val[idx], tf = cs->tt_flag[idx];
            if (tf == 1) return tv;
            if (tf == 2 && tv > alpha) alpha = tv;
            if (tf == 3 && tv < beta) beta = tv;
            if (alpha >= beta) return tv;
        }
    }
    int cnt = gen_moves(cs, ply, stm, 0, tt_mv);
    if (cnt == 0) return 0;
    int base = ply * 128, best_val = -50000, best_mv = 0;
    for (int i = 0; i < cnt; i++) {
        int best_j = i, best_s = cs->mv_buf[base + i];
        for (int j = i + 1; j < cnt; j++) {
            if (cs->mv_buf[base + j] > best_s) { best_s = cs->mv_buf[base + j]; best_j = j; }
        }
        cs->mv_buf[base + best_j] = cs->mv_buf[base + i];
        cs->mv_buf[base + i] = best_s;
        int mv = best_s & 4095, from_sq = mv >> 6, to_sq = mv & 63;
        int mover = cs->board[from_sq], cap = cs->board[to_sq];
        if (cap == 6 || cap == -6) return 19000 - ply;
        int64_t old_h = cs->hash;
        int new_p = ((mover == 1 && (to_sq >> 3) == 0) || (mover == -1 && (to_sq >> 3) == 7)) ? 5 * stm : mover;
        cs->board[from_sq] = 0; cs->board[to_sq] = new_p;
        cs->hash = old_h ^ cs->zob[(mover + 6) * 64 + from_sq] ^ cs->zob[(cap + 6) * 64 + to_sq] ^ cs->zob[(new_p + 6) * 64 + to_sq];
        int score = -alphabeta(cs, ply + 1, depth - 1, -beta, -alpha, -stm);
        cs->board[from_sq] = mover; cs->board[to_sq] = cap; cs->hash = old_h;
        if (score > best_val) { best_val = score; best_mv = mv; }
        if (score > alpha) alpha = score;
        if (alpha >= beta) break;
    }
    cs->tt_key[idx] = key; cs->tt_val[idx] = best_val; cs->tt_depth[idx] = depth;
    cs->tt_flag[idx] = (best_val <= orig_alpha) ? 3 : ((best_val >= beta) ? 2 : 1);
    cs->tt_move[idx] = best_mv;
    return best_val;
}

static void setup_position(ChessState *cs, int pos_id) {
    memset(cs->board, 0, sizeof(cs->board));
    cs->board[60] = 6; cs->board[4] = -6;
    int64_t rng = 1000003 + pos_id * 97777;
    const int w_pcs[5] = {4, 4, 5, 3, 2};
    for (int k = 0; k < 5; k++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int wsq = 32 + (int)(rng % 32);
        while (cs->board[wsq] != 0) wsq = 32 + ((wsq + 1) % 32);
        cs->board[wsq] = w_pcs[k];
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int bsq = (int)(rng % 32);
        while (cs->board[bsq] != 0) bsq = (bsq + 1) % 32;
        cs->board[bsq] = -w_pcs[k];
    }
    for (int k = 0; k < 5; k++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int wsq = 32 + (int)(rng % 24);
        while (cs->board[wsq] != 0) wsq = 32 + ((wsq + 1) % 24);
        cs->board[wsq] = 1;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int bsq = 8 + (int)(rng % 24);
        while (cs->board[bsq] != 0) bsq = 8 + ((bsq + 1) % 24);
        cs->board[bsq] = -1;
    }
    int64_t h = 0;
    for (int i = 0; i < 64; i++) h ^= cs->zob[(cs->board[i] + 6) * 64 + i];
    cs->hash = h;
}

int main(void) {
    static ChessState cs;
    const int pvals[7] = {0, 100, 320, 330, 500, 900, 20000};
    memcpy(cs.pval, pvals, sizeof(pvals));
    int64_t rng = 88776655;
    for (int i = 0; i < 13 * 64; i++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t hi = rng;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t lo = rng;
        cs.zob[i] = ((hi & 1073741823) << 31) | lo;
    }
    const int64_t mod_v = 1000000007;
    int64_t ck = 0;
    for (int pos = 0; pos < 6; pos++) {
        memset(cs.tt_flag, 0, sizeof(cs.tt_flag));
        for (int i = 0; i < 16384; i++) cs.tt_depth[i] = -1;
        setup_position(&cs, pos);
        int score = alphabeta(&cs, 0, 4, -40000, 40000, 1);
        int best_mv = cs.tt_move[(cs.hash ^ 3) & 16383];
        ck = (ck * 31 + (int64_t)(score + 50000) * 17 + best_mv) % mod_v;
    }
    printf("%" PRId64 "\n%" PRId64 "\n", cs.nodes, ck);
    return 0;
}
