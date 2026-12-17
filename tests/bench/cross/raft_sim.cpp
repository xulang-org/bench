#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_NODES = 5;
constexpr int MAX_LOG = 32768;
constexpr size_t Q_CAP = 128;

struct Msg {
    int type = 0;
    int src = 0;
    int dst = 0;
    int term = 0;
    int a = 0;
    int b = 0;
    int c = 0;
    int64_t d = 0;
    int e = 0;
    int deliver = -1;
};

void enqueue_msg(std::array<Msg, Q_CAP>& q, int mt, int src, int dst, int mterm,
                 int ma, int mb, int mc, int64_t md, int me, int del) {
    for (auto& slot : q) {
        if (slot.deliver == -1) {
            slot = Msg{mt, src, dst, mterm, ma, mb, mc, md, me, del};
            return;
        }
    }
}

}  // namespace

int main() {
    constexpr int n_ticks = 24000;
    std::array<Msg, Q_CAP> msg_q{};
    std::array<int, N_NODES> role{};
    std::array<int, N_NODES> term{};
    std::array<int, N_NODES> voted_for{};
    std::array<int, N_NODES> votes_got{};
    std::array<int, N_NODES> elec_timer{};
    std::array<int, N_NODES> commit_idx{};
    std::array<int, N_NODES> last_applied{};
    std::array<int, N_NODES> log_len{};
    std::array<int, N_NODES> isolated{};
    for (int i = 0; i < N_NODES; ++i) {
        auto ui = static_cast<size_t>(i);
        voted_for[ui] = -1;
        elec_timer[ui] = 5 + i * 3;
        log_len[ui] = 1;
    }

    std::vector<int> log_term(static_cast<size_t>(N_NODES * MAX_LOG), 0);
    std::vector<int64_t> log_cmd(static_cast<size_t>(N_NODES * MAX_LOG), 0);
    std::array<int, N_NODES * N_NODES> next_idx{};
    std::array<int, N_NODES * N_NODES> match_idx{};
    next_idx.fill(1);
    std::array<int64_t, N_NODES * 64> kv{};

    int64_t rng = 718293045;
    int64_t total_committed = 0;
    int64_t ck = 0;
    int cur_leader = -1;

    for (int tick = 0; tick < n_ticks; ++tick) {
        isolated.fill(0);
        if ((tick % 500) >= 220 && (tick % 500) < 280) {
            int epoch = tick / 500;
            int bad1 = (epoch * 2) % N_NODES;
            isolated[static_cast<size_t>(bad1)] = 1;
            if ((epoch & 1) == 0) {
                isolated[static_cast<size_t>((bad1 + 1) % N_NODES)] = 1;
            }
        }
        if (cur_leader != -1) {
            auto ucl = static_cast<size_t>(cur_leader);
            if (role[ucl] == 2 && isolated[ucl] == 0) {
                if (log_len[ucl] - commit_idx[ucl] < 16 && log_len[ucl] < MAX_LOG - 2) {
                    rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                    int64_t op = rng % 3;
                    int64_t key = (rng >> 8) & 63;
                    int64_t val = 1 + ((rng >> 14) % 997);
                    int idx = log_len[ucl];
                    size_t off = ucl * MAX_LOG + static_cast<size_t>(idx);
                    log_term[off] = term[ucl];
                    log_cmd[off] = op * 640000 + key * 10000 + val;
                    log_len[ucl] = idx + 1;
                    match_idx[ucl * N_NODES + ucl] = idx;
                }
            }
        }
        for (size_t qi = 0; qi < Q_CAP; ++qi) {
            if (msg_q[qi].deliver != -1 && msg_q[qi].deliver <= tick) {
                Msg m = msg_q[qi];
                msg_q[qi].deliver = -1;
                auto usrc = static_cast<size_t>(m.src);
                auto udst = static_cast<size_t>(m.dst);
                if (!isolated[usrc] && !isolated[udst]) {
                    if (m.term > term[udst]) {
                        term[udst] = m.term;
                        role[udst] = 0;
                        voted_for[udst] = -1;
                        if (m.dst == cur_leader) cur_leader = -1;
                    }
                    if (m.type == 0) {
                        int my_li = log_len[udst] - 1;
                        int my_lt = log_term[udst * MAX_LOG + static_cast<size_t>(my_li)];
                        bool up = (m.b > my_lt) || (m.b == my_lt && m.a >= my_li);
                        int granted = 0;
                        if (m.term >= term[udst] &&
                            (voted_for[udst] == -1 || voted_for[udst] == m.src) && up) {
                            voted_for[udst] = m.src;
                            elec_timer[udst] = 18 + ((m.dst * 3 + (tick & 7)) % 7);
                            granted = 1;
                        }
                        enqueue_msg(msg_q, 1, m.dst, m.src, term[udst], granted, 0, 0, 0, 0, tick + 1);
                    } else if (m.type == 1) {
                        if (role[udst] == 1 && m.term == term[udst] && m.a == 1) {
                            if (++votes_got[udst] >= 3) {
                                role[udst] = 2;
                                cur_leader = m.dst;
                                for (int p = 0; p < N_NODES; ++p) {
                                    auto up = static_cast<size_t>(p);
                                    next_idx[udst * N_NODES + up] = log_len[udst];
                                    match_idx[udst * N_NODES + up] =
                                        (p == m.dst) ? log_len[udst] - 1 : 0;
                                }
                            }
                        }
                    } else if (m.type == 2) {
                        int ok = 0;
                        int ack_idx = log_len[udst] - 1;
                        if (m.term >= term[udst]) {
                            role[udst] = 0;
                            elec_timer[udst] = 12 + ((m.dst * 5 + (tick & 7)) % 8);
                            if (m.a < log_len[udst] &&
                                log_term[udst * MAX_LOG + static_cast<size_t>(m.a)] == m.b) {
                                ok = 1;
                                if (m.c > 0) {
                                    int ni_idx = m.a + 1;
                                    if (ni_idx < MAX_LOG) {
                                        size_t off = udst * MAX_LOG + static_cast<size_t>(ni_idx);
                                        log_term[off] = m.c;
                                        log_cmd[off] = m.d;
                                        log_len[udst] = ni_idx + 1;
                                    }
                                    ack_idx = m.a + 1;
                                } else {
                                    ack_idx = m.a;
                                }
                                int new_c = std::min(m.e, log_len[udst] - 1);
                                if (new_c > commit_idx[udst]) commit_idx[udst] = new_c;
                            } else if (m.a < log_len[udst]) {
                                ack_idx = m.a;
                            }
                        }
                        enqueue_msg(msg_q, 3, m.dst, m.src, term[udst], ok, ack_idx, 0, 0, 0, tick + 1);
                    } else {
                        if (role[udst] == 2 && m.term == term[udst]) {
                            size_t idx_p = udst * N_NODES + usrc;
                            if (m.a == 1) {
                                if (m.b > match_idx[idx_p]) match_idx[idx_p] = m.b;
                                if (m.b + 1 > next_idx[idx_p]) next_idx[idx_p] = m.b + 1;
                                for (int nn = log_len[udst] - 1; nn > commit_idx[udst]; --nn) {
                                    if (log_term[udst * MAX_LOG + static_cast<size_t>(nn)] == term[udst]) {
                                        int cnt = 0;
                                        for (size_t p = 0; p < N_NODES; ++p) {
                                            if (match_idx[udst * N_NODES + p] >= nn) ++cnt;
                                        }
                                        if (cnt >= 3) {
                                            commit_idx[udst] = nn;
                                            break;
                                        }
                                    }
                                }
                            } else {
                                if (m.b > 0 && m.b < next_idx[idx_p]) next_idx[idx_p] = m.b;
                                else if (next_idx[idx_p] > 1) --next_idx[idx_p];
                            }
                        }
                    }
                }
            }
        }
        for (int nd = 0; nd < N_NODES; ++nd) {
            auto und = static_cast<size_t>(nd);
            if (role[und] == 2) {
                for (int p = 0; p < N_NODES; ++p) {
                    if (p != nd) {
                        int nx = next_idx[und * N_NODES + static_cast<size_t>(p)];
                        int pi = nx - 1;
                        int pt = log_term[und * MAX_LOG + static_cast<size_t>(pi)];
                        int et = (nx < log_len[und]) ? log_term[und * MAX_LOG + static_cast<size_t>(nx)] : 0;
                        int64_t ec = (nx < log_len[und]) ? log_cmd[und * MAX_LOG + static_cast<size_t>(nx)] : 0;
                        enqueue_msg(msg_q, 2, nd, p, term[und], pi, pt, et, ec, commit_idx[und], tick + 1);
                    }
                }
            } else {
                if (--elec_timer[und] <= 0) {
                    ++term[und];
                    role[und] = 1;
                    voted_for[und] = nd;
                    votes_got[und] = 1;
                    elec_timer[und] = 25 + ((nd * 5 + (tick & 7)) % 9);
                    int li = log_len[und] - 1;
                    int lt = log_term[und * MAX_LOG + static_cast<size_t>(li)];
                    for (int p = 0; p < N_NODES; ++p) {
                        if (p != nd) {
                            enqueue_msg(msg_q, 0, nd, p, term[und], li, lt, 0, 0, 0, tick + 1);
                        }
                    }
                }
            }
            while (last_applied[und] < commit_idx[und]) {
                int ai = ++last_applied[und];
                int64_t cmd = log_cmd[und * MAX_LOG + static_cast<size_t>(ai)];
                int64_t op = cmd / 640000;
                int64_t rem = cmd % 640000;
                int64_t key = rem / 10000;
                int64_t val = rem % 10000;
                size_t kidx = und * 64 + static_cast<size_t>(key);
                if (op == 0) kv[kidx] = val;
                else if (op == 1) kv[kidx] = (kv[kidx] + val) % 1000000;
                else kv[kidx] ^= val;
                ++total_committed;
                ck = (ck * 31 + nd * 7 + ai + kv[kidx]) % MOD_V;
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_committed),
                static_cast<long long>(ck));
    return 0;
}
