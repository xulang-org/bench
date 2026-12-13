const std = @import("std");

const RichardsState = struct {
    pkt_link: [8]i64 = @splat(0),
    pkt_id: [8]i64 = @splat(0),
    pkt_kind: [8]i64 = @splat(0),
    pkt_datum: [8]i64 = @splat(0),
    pkt_data: [32]i64 = @splat(0),
    pkt_n: i64 = 0,
    t_link: [6]i64 = @splat(0),
    t_pri: [6]i64 = @splat(0),
    t_inp: [6]i64 = @splat(0),
    t_pkt_pend: [6]i64 = @splat(0),
    t_waiting: [6]i64 = @splat(0),
    t_holding: [6]i64 = @splat(0),
    t_v1: [6]i64 = @splat(0),
    t_v2: [6]i64 = @splat(0),
    task_list: i64 = -1,
    queue_count: i64 = 0,
    hold_count: i64 = 0,
    cur: i64 = -1,
    cur_id: i64 = -1,

    fn createPkt(self: *RichardsState, link: i64, identity: i64, kind: i64) i64 {
        const idx = self.pkt_n;
        self.pkt_n += 1;
        const u: usize = @intCast(idx);
        self.pkt_link[u] = link;
        self.pkt_id[u] = identity;
        self.pkt_kind[u] = kind;
        self.pkt_datum[u] = 0;
        const base = u * 4;
        self.pkt_data[base] = 0;
        self.pkt_data[base + 1] = 0;
        self.pkt_data[base + 2] = 0;
        self.pkt_data[base + 3] = 0;
        return idx;
    }

    fn appendPkt(self: *RichardsState, pkt: i64, head: i64) i64 {
        self.pkt_link[@intCast(pkt)] = -1;
        if (head == -1) return pkt;
        var cur = head;
        while (self.pkt_link[@intCast(cur)] != -1) {
            cur = self.pkt_link[@intCast(cur)];
        }
        self.pkt_link[@intCast(cur)] = pkt;
        return head;
    }

    fn addTask(self: *RichardsState, tid: usize, pri: i64, inp: i64, pkt_p: i64, wait_f: i64, hold_f: i64, v1: i64, v2: i64) void {
        self.t_link[tid] = self.task_list;
        self.t_pri[tid] = pri;
        self.t_inp[tid] = inp;
        self.t_pkt_pend[tid] = pkt_p;
        self.t_waiting[tid] = wait_f;
        self.t_holding[tid] = hold_f;
        self.t_v1[tid] = v1;
        self.t_v2[tid] = v2;
        self.task_list = @intCast(tid);
    }

    fn queuePkt(self: *RichardsState, p: i64) i64 {
        const up: usize = @intCast(p);
        const dest = self.pkt_id[up];
        if (dest < 0 or dest >= 6) return -1;
        const ud: usize = @intCast(dest);
        self.queue_count += 1;
        self.pkt_link[up] = -1;
        self.pkt_id[up] = self.cur_id;
        if (self.t_inp[ud] == -1) {
            self.t_inp[ud] = p;
            self.t_pkt_pend[ud] = 1;
            if (self.t_pri[ud] > self.t_pri[@intCast(self.cur)]) return dest;
        } else {
            self.t_inp[ud] = self.appendPkt(p, self.t_inp[ud]);
        }
        return self.cur;
    }

    fn runOnce(self: *RichardsState) void {
        self.pkt_n = 0;
        self.task_list = -1;
        self.queue_count = 0;
        self.hold_count = 0;
        self.cur_id = -1;

        self.addTask(0, 0, -1, 0, 0, 0, 1, 10000);

        var wq = self.createPkt(-1, 1, 1);
        wq = self.createPkt(wq, 1, 1);
        self.addTask(1, 1000, wq, 1, 1, 0, 2, 0);

        wq = self.createPkt(-1, 4, 0);
        wq = self.createPkt(wq, 4, 0);
        wq = self.createPkt(wq, 4, 0);
        self.addTask(2, 2000, wq, 1, 1, 0, -1, -1);

        wq = self.createPkt(-1, 5, 0);
        wq = self.createPkt(wq, 5, 0);
        wq = self.createPkt(wq, 5, 0);
        self.addTask(3, 3000, wq, 1, 1, 0, -1, -1);

        self.addTask(4, 4000, -1, 0, 1, 0, -1, 0);
        self.addTask(5, 5000, -1, 0, 1, 0, -1, 0);

        self.cur = self.task_list;
        while (self.cur != -1) {
            const c: usize = @intCast(self.cur);
            if (self.t_holding[c] != 0 or (self.t_pkt_pend[c] == 0 and self.t_waiting[c] != 0)) {
                self.cur = self.t_link[c];
                continue;
            }
            self.cur_id = self.cur;
            var msg: i64 = -1;
            if (self.t_holding[c] == 0 and self.t_waiting[c] != 0 and self.t_pkt_pend[c] != 0) {
                msg = self.t_inp[c];
                self.t_inp[c] = self.pkt_link[@intCast(msg)];
                self.t_pkt_pend[c] = if (self.t_inp[c] == -1) 0 else 1;
                self.t_waiting[c] = 0;
                self.t_holding[c] = 0;
            }

            const cid = self.cur_id;
            if (cid == 0) {
                self.t_v2[c] -= 1;
                if (self.t_v2[c] == 0) {
                    self.hold_count += 1;
                    self.t_holding[c] = 1;
                    self.cur = self.t_link[c];
                } else if ((self.t_v1[c] & 1) == 0) {
                    self.t_v1[c] = self.t_v1[c] >> 1;
                    self.t_holding[4] = 0;
                    if (self.t_pri[4] > self.t_pri[c]) self.cur = 4;
                } else {
                    self.t_v1[c] = (self.t_v1[c] >> 1) ^ 53256;
                    self.t_holding[5] = 0;
                    if (self.t_pri[5] > self.t_pri[c]) self.cur = 5;
                }
            } else if (cid == 1) {
                if (msg == -1) {
                    self.t_waiting[c] = 1;
                } else {
                    self.t_v1[c] = if (self.t_v1[c] == 2) 3 else 2;
                    const um: usize = @intCast(msg);
                    self.pkt_id[um] = self.t_v1[c];
                    self.pkt_datum[um] = 0;
                    const base = um * 4;
                    var i: usize = 0;
                    while (i < 4) : (i += 1) {
                        self.t_v2[c] += 1;
                        if (self.t_v2[c] > 26) self.t_v2[c] = 1;
                        self.pkt_data[base + i] = 64 + self.t_v2[c];
                    }
                    self.cur = self.queuePkt(msg);
                }
            } else if (cid == 2 or cid == 3) {
                if (msg != -1) {
                    if (self.pkt_kind[@intCast(msg)] == 1) {
                        self.t_v1[c] = self.appendPkt(msg, self.t_v1[c]);
                    } else {
                        self.t_v2[c] = self.appendPkt(msg, self.t_v2[c]);
                    }
                }
                const wp = self.t_v1[c];
                if (wp == -1) {
                    self.t_waiting[c] = 1;
                } else {
                    const uwp: usize = @intCast(wp);
                    const cnt = self.pkt_datum[uwp];
                    if (cnt >= 4) {
                        self.t_v1[c] = self.pkt_link[uwp];
                        self.cur = self.queuePkt(wp);
                    } else {
                        const dp = self.t_v2[c];
                        if (dp == -1) {
                            self.t_waiting[c] = 1;
                        } else {
                            const udp: usize = @intCast(dp);
                            self.t_v2[c] = self.pkt_link[udp];
                            self.pkt_datum[udp] = self.pkt_data[uwp * 4 + @as(usize, @intCast(cnt))];
                            self.pkt_datum[uwp] = cnt + 1;
                            self.cur = self.queuePkt(dp);
                        }
                    }
                }
            } else {
                if (msg == -1) {
                    if (self.t_v1[c] == -1) {
                        self.t_waiting[c] = 1;
                    } else {
                        const fp = self.t_v1[c];
                        self.t_v1[c] = -1;
                        self.cur = self.queuePkt(fp);
                    }
                } else {
                    self.t_v1[c] = msg;
                    self.hold_count += 1;
                    self.t_holding[c] = 1;
                    self.cur = self.t_link[c];
                }
            }
        }
    }
};

pub fn main(init: std.process.Init) !void {
    var st = RichardsState{};
    var tot_q: i64 = 0;
    var tot_h: i64 = 0;
    var r: usize = 0;
    while (r < 50) : (r += 1) {
        st.runOnce();
        tot_q += st.queue_count;
        tot_h += st.hold_count;
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ tot_q, tot_h });
    try writer.interface.flush();
}
