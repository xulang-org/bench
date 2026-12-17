#include <array>
#include <cstdint>
#include <cstdio>

struct RichardsState {
    std::array<int64_t, 8> pkt_link{};
    std::array<int64_t, 8> pkt_id{};
    std::array<int64_t, 8> pkt_kind{};
    std::array<int64_t, 8> pkt_datum{};
    std::array<int64_t, 32> pkt_data{};
    int64_t pkt_n = 0;

    std::array<int64_t, 6> t_link{};
    std::array<int64_t, 6> t_pri{};
    std::array<int64_t, 6> t_inp{};
    std::array<int64_t, 6> t_pkt_pend{};
    std::array<int64_t, 6> t_waiting{};
    std::array<int64_t, 6> t_holding{};
    std::array<int64_t, 6> t_v1{};
    std::array<int64_t, 6> t_v2{};

    int64_t task_list = -1;
    int64_t queue_count = 0;
    int64_t hold_count = 0;
    int64_t cur = -1;
    int64_t cur_id = -1;

    int64_t create_pkt(int64_t link, int64_t identity, int64_t kind) {
        int64_t idx = pkt_n++;
        pkt_link[idx] = link;
        pkt_id[idx] = identity;
        pkt_kind[idx] = kind;
        pkt_datum[idx] = 0;
        int64_t base = idx * 4;
        pkt_data[base] = 0;
        pkt_data[base + 1] = 0;
        pkt_data[base + 2] = 0;
        pkt_data[base + 3] = 0;
        return idx;
    }

    int64_t append_pkt(int64_t pkt, int64_t head) {
        pkt_link[pkt] = -1;
        if (head == -1) {
            return pkt;
        }
        int64_t p = head;
        while (pkt_link[p] != -1) {
            p = pkt_link[p];
        }
        pkt_link[p] = pkt;
        return head;
    }

    void add_task(int64_t tid, int64_t pri, int64_t inp, int64_t pkt_p,
                  int64_t wait_f, int64_t hold_f, int64_t v1, int64_t v2) {
        t_link[tid] = task_list;
        t_pri[tid] = pri;
        t_inp[tid] = inp;
        t_pkt_pend[tid] = pkt_p;
        t_waiting[tid] = wait_f;
        t_holding[tid] = hold_f;
        t_v1[tid] = v1;
        t_v2[tid] = v2;
        task_list = tid;
    }

    int64_t queue_pkt(int64_t p) {
        int64_t dest = pkt_id[p];
        if (dest < 0 || dest >= 6) {
            return -1;
        }
        queue_count += 1;
        pkt_link[p] = -1;
        pkt_id[p] = cur_id;
        if (t_inp[dest] == -1) {
            t_inp[dest] = p;
            t_pkt_pend[dest] = 1;
            if (t_pri[dest] > t_pri[cur]) {
                return dest;
            }
        } else {
            t_inp[dest] = append_pkt(p, t_inp[dest]);
        }
        return cur;
    }

    void run_once() {
        pkt_n = 0;
        task_list = -1;
        queue_count = 0;
        hold_count = 0;
        cur_id = -1;

        add_task(0, 0, -1, 0, 0, 0, 1, 10000);

        int64_t wq = create_pkt(-1, 1, 1);
        wq = create_pkt(wq, 1, 1);
        add_task(1, 1000, wq, 1, 1, 0, 2, 0);

        wq = create_pkt(-1, 4, 0);
        wq = create_pkt(wq, 4, 0);
        wq = create_pkt(wq, 4, 0);
        add_task(2, 2000, wq, 1, 1, 0, -1, -1);

        wq = create_pkt(-1, 5, 0);
        wq = create_pkt(wq, 5, 0);
        wq = create_pkt(wq, 5, 0);
        add_task(3, 3000, wq, 1, 1, 0, -1, -1);

        add_task(4, 4000, -1, 0, 1, 0, -1, 0);
        add_task(5, 5000, -1, 0, 1, 0, -1, 0);

        cur = task_list;
        while (cur != -1) {
            int64_t c = cur;
            if (t_holding[c] != 0 || (t_pkt_pend[c] == 0 && t_waiting[c] != 0)) {
                cur = t_link[c];
                continue;
            }
            cur_id = c;
            int64_t msg = -1;
            if (t_holding[c] == 0 && t_waiting[c] != 0 && t_pkt_pend[c] != 0) {
                msg = t_inp[c];
                t_inp[c] = pkt_link[msg];
                t_pkt_pend[c] = (t_inp[c] == -1) ? 0 : 1;
                t_waiting[c] = 0;
                t_holding[c] = 0;
            }

            int64_t cid = cur_id;
            if (cid == 0) {
                t_v2[c] -= 1;
                if (t_v2[c] == 0) {
                    hold_count += 1;
                    t_holding[c] = 1;
                    cur = t_link[c];
                } else if ((t_v1[c] & 1) == 0) {
                    t_v1[c] = t_v1[c] >> 1;
                    t_holding[4] = 0;
                    if (t_pri[4] > t_pri[c]) {
                        cur = 4;
                    }
                } else {
                    t_v1[c] = (t_v1[c] >> 1) ^ 53256;
                    t_holding[5] = 0;
                    if (t_pri[5] > t_pri[c]) {
                        cur = 5;
                    }
                }
            } else if (cid == 1) {
                if (msg == -1) {
                    t_waiting[c] = 1;
                } else {
                    t_v1[c] = (t_v1[c] == 2) ? 3 : 2;
                    pkt_id[msg] = t_v1[c];
                    pkt_datum[msg] = 0;
                    int64_t base = msg * 4;
                    for (int64_t i = 0; i < 4; i++) {
                        t_v2[c] += 1;
                        if (t_v2[c] > 26) {
                            t_v2[c] = 1;
                        }
                        pkt_data[base + i] = 64 + t_v2[c];
                    }
                    cur = queue_pkt(msg);
                }
            } else if (cid == 2 || cid == 3) {
                if (msg != -1) {
                    if (pkt_kind[msg] == 1) {
                        t_v1[c] = append_pkt(msg, t_v1[c]);
                    } else {
                        t_v2[c] = append_pkt(msg, t_v2[c]);
                    }
                }
                int64_t wp = t_v1[c];
                if (wp == -1) {
                    t_waiting[c] = 1;
                } else {
                    int64_t cnt = pkt_datum[wp];
                    if (cnt >= 4) {
                        t_v1[c] = pkt_link[wp];
                        cur = queue_pkt(wp);
                    } else {
                        int64_t dp = t_v2[c];
                        if (dp == -1) {
                            t_waiting[c] = 1;
                        } else {
                            t_v2[c] = pkt_link[dp];
                            pkt_datum[dp] = pkt_data[wp * 4 + cnt];
                            pkt_datum[wp] = cnt + 1;
                            cur = queue_pkt(dp);
                        }
                    }
                }
            } else {
                if (msg == -1) {
                    if (t_v1[c] == -1) {
                        t_waiting[c] = 1;
                    } else {
                        int64_t fp = t_v1[c];
                        t_v1[c] = -1;
                        cur = queue_pkt(fp);
                    }
                } else {
                    t_v1[c] = msg;
                    hold_count += 1;
                    t_holding[c] = 1;
                    cur = t_link[c];
                }
            }
        }
    }
};

int main() {
    RichardsState st;
    int64_t tot_q = 0;
    int64_t tot_h = 0;
    for (int64_t r = 0; r < 50; r++) {
        st.run_once();
        tot_q += st.queue_count;
        tot_h += st.hold_count;
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(tot_q), static_cast<long long>(tot_h));
    return 0;
}
