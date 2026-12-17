#include <array>
#include <cstdint>
#include <cstdio>
#include <memory>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr std::array<int, 8> K_DR = {-2, -2, -1, -1, 1, 1, 2, 2};
constexpr std::array<int, 8> K_DF = {-1, 1, -2, 2, -2, 2, -1, 1};
constexpr std::array<int, 8> S_DR = {-1, 1, 0, 0, -1, -1, 1, 1};
constexpr std::array<int, 8> S_DF = {0, 0, -1, 1, -1, 1, -1, 1};

struct ChessState {
    std::array<int, 64> board{};
    std::array<uint64_t, 13 * 64> zob{};
    std::array<uint64_t, 16384> tt_key{};
    std::array<int, 16384> tt_val{};
    std::array<int, 16384> tt_depth{};
    std::array<int, 16384> tt_flag{};
    std::array<int, 16384> tt_move{};
    std::array<int, 16 * 128> mv_buf{};
    std::array<int, 7> pval = {0, 100, 320, 330, 500, 900, 20000};
    int64_t nodes = 0;
    uint64_t hash = 0;

    int eval_board(int stm) const {
        int sc = 0;
        for (int sq = 0; sq < 64; ++sq) {
            int p = board[static_cast<size_t>(sq)];
            if (p != 0) {
                int r = sq >> 3;
                int f = sq & 7;
                int cr = r > 3 ? 7 - r : r;
                int cf = f > 3 ? 7 - f : f;
                int center = (cr + cf) * 4;
                if (p > 0) {
                    sc += pval[static_cast<size_t>(p)] + center;
                    if (p == 1) sc += (7 - r) * 5;
                } else {
                    int ap = -p;
                    sc -= pval[static_cast<size_t>(ap)] + center;
                    if (ap == 1) sc -= r * 5;
                }
            }
        }
        return sc * stm;
    }

    int gen_moves(int ply, int stm, bool caps_only, int tt_mv) {
        size_t base = static_cast<size_t>(ply) * 128;
        int cnt = 0;
        for (int sq = 0; sq < 64; ++sq) {
            int p = board[static_cast<size_t>(sq)];
            if ((stm == 1 && p > 0) || (stm == -1 && p < 0)) {
                int ap = p * stm;
                int r = sq >> 3;
                int f = sq & 7;
                if (ap == 1) {
                    int dr = (stm == 1) ? -1 : 1;
                    int nr = r + dr;
                    if (nr >= 0 && nr < 8) {
                        if (!caps_only) {
                            int tsq = nr * 8 + f;
                            if (board[static_cast<size_t>(tsq)] == 0) {
                                int sc = (nr == 0 || nr == 7) ? 800 : 10;
                                int mv = (sq << 6) | tsq;
                                if (mv == tt_mv) sc += 10000;
                                mv_buf[base + static_cast<size_t>(cnt++)] = (sc << 16) | mv;
                                if ((stm == 1 && r == 6) || (stm == -1 && r == 1)) {
                                    int tsq2 = (r + dr * 2) * 8 + f;
                                    if (board[static_cast<size_t>(tsq2)] == 0) {
                                        int mv2 = (sq << 6) | tsq2;
                                        int sc2 = 15 + (mv2 == tt_mv ? 10000 : 0);
                                        mv_buf[base + static_cast<size_t>(cnt++)] = (sc2 << 16) | mv2;
                                    }
                                }
                            }
                        }
                        for (int df = -1; df <= 1; df += 2) {
                            int nf = f + df;
                            if (nf >= 0 && nf < 8) {
                                int tsq = nr * 8 + nf;
                                int tp = board[static_cast<size_t>(tsq)];
                                if (tp * stm < 0) {
                                    int mv = (sq << 6) | tsq;
                                    int sc = 1000 + pval[static_cast<size_t>(-tp * stm)] - 10 +
                                             (mv == tt_mv ? 10000 : 0);
                                    mv_buf[base + static_cast<size_t>(cnt++)] = (sc << 16) | mv;
                                }
                            }
                        }
                    }
                } else if (ap == 2) {
                    for (size_t k = 0; k < 8; ++k) {
                        int nr = r + K_DR[k];
                        int nf = f + K_DF[k];
                        if (nr >= 0 && nr < 8 && nf >= 0 && nf < 8) {
                            int tsq = nr * 8 + nf;
                            int tp = board[static_cast<size_t>(tsq)];
                            int mv = (sq << 6) | tsq;
                            if (tp == 0 && !caps_only) {
                                mv_buf[base + static_cast<size_t>(cnt++)] =
                                    ((25 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                            } else if (tp * stm < 0) {
                                mv_buf[base + static_cast<size_t>(cnt++)] =
                                    ((1000 + pval[static_cast<size_t>(-tp * stm)] - 32 +
                                      (mv == tt_mv ? 10000 : 0)) << 16) |
                                    mv;
                            }
                        }
                    }
                } else if (ap == 6) {
                    for (int dr = -1; dr <= 1; ++dr) {
                        for (int df = -1; df <= 1; ++df) {
                            if (dr == 0 && df == 0) continue;
                            int nr = r + dr;
                            int nf = f + df;
                            if (nr >= 0 && nr < 8 && nf >= 0 && nf < 8) {
                                int tsq = nr * 8 + nf;
                                int tp = board[static_cast<size_t>(tsq)];
                                int mv = (sq << 6) | tsq;
                                if (tp == 0 && !caps_only) {
                                    mv_buf[base + static_cast<size_t>(cnt++)] =
                                        ((5 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                                } else if (tp * stm < 0) {
                                    mv_buf[base + static_cast<size_t>(cnt++)] =
                                        ((1000 + pval[static_cast<size_t>(-tp * stm)] - 200 +
                                          (mv == tt_mv ? 10000 : 0)) << 16) |
                                        mv;
                                }
                            }
                        }
                    }
                } else {
                    size_t d_beg = (ap == 3) ? 4 : 0;
                    size_t d_end = (ap == 4) ? 4 : 8;
                    for (size_t d = d_beg; d < d_end; ++d) {
                        int dr = S_DR[d];
                        int df = S_DF[d];
                        int nr = r + dr;
                        int nf = f + df;
                        while (nr >= 0 && nr < 8 && nf >= 0 && nf < 8) {
                            int tsq = nr * 8 + nf;
                            int tp = board[static_cast<size_t>(tsq)];
                            int mv = (sq << 6) | tsq;
                            if (tp == 0) {
                                if (!caps_only) {
                                    mv_buf[base + static_cast<size_t>(cnt++)] =
                                        ((20 + (mv == tt_mv ? 10000 : 0)) << 16) | mv;
                                }
                                nr += dr;
                                nf += df;
                            } else {
                                if (tp * stm < 0) {
                                    mv_buf[base + static_cast<size_t>(cnt++)] =
                                        ((1000 + pval[static_cast<size_t>(-tp * stm)] - ap * 10 +
                                          (mv == tt_mv ? 10000 : 0)) << 16) |
                                        mv;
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

    int qsearch(int ply, int alpha, int beta, int stm) {
        ++nodes;
        int stand_pat = eval_board(stm);
        if (stand_pat >= beta) return beta;
        if (stand_pat > alpha) alpha = stand_pat;
        if (ply >= 12) return alpha;
        int cnt = gen_moves(ply, stm, true, 0);
        size_t base = static_cast<size_t>(ply) * 128;
        for (int i = 0; i < cnt; ++i) {
            int best_j = i;
            int best_s = mv_buf[base + static_cast<size_t>(i)];
            for (int j = i + 1; j < cnt; ++j) {
                int cand = mv_buf[base + static_cast<size_t>(j)];
                if (cand > best_s) {
                    best_s = cand;
                    best_j = j;
                }
            }
            mv_buf[base + static_cast<size_t>(best_j)] = mv_buf[base + static_cast<size_t>(i)];
            mv_buf[base + static_cast<size_t>(i)] = best_s;
            int mv = best_s & 4095;
            int from_sq = mv >> 6;
            int to_sq = mv & 63;
            int mover = board[static_cast<size_t>(from_sq)];
            int cap = board[static_cast<size_t>(to_sq)];
            if (cap == 6 || cap == -6) return 19000 - ply;
            uint64_t old_h = hash;
            int new_p = ((mover == 1 && (to_sq >> 3) == 0) || (mover == -1 && (to_sq >> 3) == 7))
                            ? 5 * stm
                            : mover;
            board[static_cast<size_t>(from_sq)] = 0;
            board[static_cast<size_t>(to_sq)] = new_p;
            hash = old_h ^ zob[static_cast<size_t>((mover + 6) * 64 + from_sq)] ^
                   zob[static_cast<size_t>((cap + 6) * 64 + to_sq)] ^
                   zob[static_cast<size_t>((new_p + 6) * 64 + to_sq)];
            int score = -qsearch(ply + 1, -beta, -alpha, -stm);
            board[static_cast<size_t>(from_sq)] = mover;
            board[static_cast<size_t>(to_sq)] = cap;
            hash = old_h;
            if (score >= beta) return beta;
            if (score > alpha) alpha = score;
        }
        return alpha;
    }

    int alphabeta(int ply, int depth, int alpha, int beta, int stm) {
        if (depth <= 0) return qsearch(ply, alpha, beta, stm);
        ++nodes;
        int orig_alpha = alpha;
        uint64_t key = hash ^ static_cast<uint64_t>(stm + 2);
        auto idx = static_cast<size_t>(key & 16383ULL);
        int tt_mv = 0;
        if (tt_flag[idx] != 0 && tt_key[idx] == key) {
            tt_mv = tt_move[idx];
            if (tt_depth[idx] >= depth) {
                int tv = tt_val[idx];
                int tf = tt_flag[idx];
                if (tf == 1) return tv;
                if (tf == 2 && tv > alpha) alpha = tv;
                if (tf == 3 && tv < beta) beta = tv;
                if (alpha >= beta) return tv;
            }
        }
        int cnt = gen_moves(ply, stm, false, tt_mv);
        if (cnt == 0) return 0;
        size_t base = static_cast<size_t>(ply) * 128;
        int best_val = -50000;
        int best_mv = 0;
        for (int i = 0; i < cnt; ++i) {
            int best_j = i;
            int best_s = mv_buf[base + static_cast<size_t>(i)];
            for (int j = i + 1; j < cnt; ++j) {
                int cand = mv_buf[base + static_cast<size_t>(j)];
                if (cand > best_s) {
                    best_s = cand;
                    best_j = j;
                }
            }
            mv_buf[base + static_cast<size_t>(best_j)] = mv_buf[base + static_cast<size_t>(i)];
            mv_buf[base + static_cast<size_t>(i)] = best_s;
            int mv = best_s & 4095;
            int from_sq = mv >> 6;
            int to_sq = mv & 63;
            int mover = board[static_cast<size_t>(from_sq)];
            int cap = board[static_cast<size_t>(to_sq)];
            if (cap == 6 || cap == -6) return 19000 - ply;
            uint64_t old_h = hash;
            int new_p = ((mover == 1 && (to_sq >> 3) == 0) || (mover == -1 && (to_sq >> 3) == 7))
                            ? 5 * stm
                            : mover;
            board[static_cast<size_t>(from_sq)] = 0;
            board[static_cast<size_t>(to_sq)] = new_p;
            hash = old_h ^ zob[static_cast<size_t>((mover + 6) * 64 + from_sq)] ^
                   zob[static_cast<size_t>((cap + 6) * 64 + to_sq)] ^
                   zob[static_cast<size_t>((new_p + 6) * 64 + to_sq)];
            int score = -alphabeta(ply + 1, depth - 1, -beta, -alpha, -stm);
            board[static_cast<size_t>(from_sq)] = mover;
            board[static_cast<size_t>(to_sq)] = cap;
            hash = old_h;
            if (score > best_val) {
                best_val = score;
                best_mv = mv;
            }
            if (score > alpha) alpha = score;
            if (alpha >= beta) break;
        }
        tt_key[idx] = key;
        tt_val[idx] = best_val;
        tt_depth[idx] = depth;
        tt_flag[idx] = (best_val <= orig_alpha) ? 3 : ((best_val >= beta) ? 2 : 1);
        tt_move[idx] = best_mv;
        return best_val;
    }

    void setup_position(int pos_id) {
        board.fill(0);
        board[60] = 6;
        board[4] = -6;
        int64_t rng = 1000003LL + static_cast<int64_t>(pos_id) * 97777LL;
        constexpr std::array<int, 5> w_pcs = {4, 4, 5, 3, 2};
        for (size_t k = 0; k < 5; ++k) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int wsq = 32 + static_cast<int>(rng % 32);
            while (board[static_cast<size_t>(wsq)] != 0) wsq = 32 + ((wsq + 1) % 32);
            board[static_cast<size_t>(wsq)] = w_pcs[k];
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int bsq = static_cast<int>(rng % 32);
            while (board[static_cast<size_t>(bsq)] != 0) bsq = (bsq + 1) % 32;
            board[static_cast<size_t>(bsq)] = -w_pcs[k];
        }
        for (int k = 0; k < 5; ++k) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int wsq = 32 + static_cast<int>(rng % 24);
            while (board[static_cast<size_t>(wsq)] != 0) wsq = 32 + ((wsq + 1) % 24);
            board[static_cast<size_t>(wsq)] = 1;
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int bsq = 8 + static_cast<int>(rng % 24);
            while (board[static_cast<size_t>(bsq)] != 0) bsq = 8 + ((bsq + 1) % 24);
            board[static_cast<size_t>(bsq)] = -1;
        }
        uint64_t h = 0;
        for (int i = 0; i < 64; ++i) {
            h ^= zob[static_cast<size_t>((board[static_cast<size_t>(i)] + 6) * 64 + i)];
        }
        hash = h;
    }
};

}  // namespace

int main() {
    auto cs = std::make_unique<ChessState>();
    int64_t rng = 88776655;
    for (size_t i = 0; i < 13 * 64; ++i) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        uint64_t hi = static_cast<uint64_t>(rng);
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        uint64_t lo = static_cast<uint64_t>(rng);
        cs->zob[i] = ((hi & 1073741823ULL) << 31) | lo;
    }

    int64_t ck = 0;
    for (int pos = 0; pos < 6; ++pos) {
        cs->tt_flag.fill(0);
        cs->tt_depth.fill(-1);
        cs->setup_position(pos);
        int score = cs->alphabeta(0, 4, -40000, 40000, 1);
        int best_mv = cs->tt_move[static_cast<size_t>((cs->hash ^ 3ULL) & 16383ULL)];
        ck = (ck * 31 + static_cast<int64_t>(score + 50000) * 17 + best_mv) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(cs->nodes),
                static_cast<long long>(ck));
    return 0;
}
