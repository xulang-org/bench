const N_NODES: usize = 5;
const MAX_LOG: usize = 32768;
const Q_CAP: usize = 128;

#[derive(Clone, Copy)]
struct Msg {
    mt: i32,
    src: usize,
    dst: usize,
    mterm: i32,
    ma: i32,
    mb: i32,
    mc: i32,
    md: i64,
    me: i32,
    deliver: i32,
}

fn enqueue(msgs: &mut [Msg; Q_CAP], m: Msg) {
    for slot in msgs.iter_mut() {
        if slot.deliver == -1 {
            *slot = m;
            return;
        }
    }
}

fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n_ticks = 24000i32;

    let mut role = [0i32; N_NODES];
    let mut term = [0i32; N_NODES];
    let mut voted_for = [-1i32; N_NODES];
    let mut votes_got = [0i32; N_NODES];
    let mut elec_timer = [0i32; N_NODES];
    for i in 0..N_NODES {
        elec_timer[i] = 5 + i as i32 * 3;
    }
    let mut commit_idx = [0i32; N_NODES];
    let mut last_applied = [0i32; N_NODES];
    let mut log_len = [1usize; N_NODES];
    let mut isolated = [0i32; N_NODES];

    let mut log_term = vec![0i32; N_NODES * MAX_LOG];
    let mut log_cmd = vec![0i64; N_NODES * MAX_LOG];
    let mut next_idx = [1usize; N_NODES * N_NODES];
    let mut match_idx = [0i32; N_NODES * N_NODES];
    let mut kv = [0i64; N_NODES * 64];

    let mut msgs = [Msg { mt: 0, src: 0, dst: 0, mterm: 0, ma: 0, mb: 0, mc: 0, md: 0, me: 0, deliver: -1 }; Q_CAP];
    let mut rng: i64 = 718293045;
    let (mut total_committed, mut ck) = (0i64, 0i64);
    let mut cur_leader: i32 = -1;

    for tick in 0..n_ticks {
        isolated.fill(0);
        if (tick % 500) >= 220 && (tick % 500) < 280 {
            let epoch = (tick / 500) as usize;
            let bad1 = (epoch * 2) % N_NODES;
            isolated[bad1] = 1;
            if (epoch & 1) == 0 {
                isolated[(bad1 + 1) % N_NODES] = 1;
            }
        }
        if cur_leader != -1 {
            let cl = cur_leader as usize;
            if role[cl] == 2 && isolated[cl] == 0 && (log_len[cl] as i32 - commit_idx[cl]) < 16 && log_len[cl] < MAX_LOG - 2 {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                let (op, key, val) = (rng % 3, (rng >> 8) & 63, 1 + ((rng >> 14) % 997));
                let idx = log_len[cl];
                log_term[cl * MAX_LOG + idx] = term[cl];
                log_cmd[cl * MAX_LOG + idx] = op * 640000 + key * 10000 + val;
                log_len[cl] = idx + 1;
                match_idx[cl * N_NODES + cl] = idx as i32;
            }
        }
        for qi in 0..Q_CAP {
            if msgs[qi].deliver != -1 && msgs[qi].deliver <= tick {
                let m = msgs[qi];
                msgs[qi].deliver = -1;
                if isolated[m.src] == 0 && isolated[m.dst] == 0 {
                    if m.mterm > term[m.dst] {
                        term[m.dst] = m.mterm;
                        role[m.dst] = 0;
                        voted_for[m.dst] = -1;
                        if m.dst as i32 == cur_leader { cur_leader = -1; }
                    }
                    if m.mt == 0 {
                        let my_li = log_len[m.dst] - 1;
                        let my_lt = log_term[m.dst * MAX_LOG + my_li];
                        let up = (m.mb > my_lt) || (m.mb == my_lt && m.ma >= my_li as i32);
                        let mut granted = 0;
                        if m.mterm >= term[m.dst] && (voted_for[m.dst] == -1 || voted_for[m.dst] == m.src as i32) && up {
                            voted_for[m.dst] = m.src as i32;
                            elec_timer[m.dst] = 18 + ((m.dst as i32 * 3 + (tick & 7)) % 7);
                            granted = 1;
                        }
                        enqueue(&mut msgs, Msg { mt: 1, src: m.dst, dst: m.src, mterm: term[m.dst], ma: granted, mb: 0, mc: 0, md: 0, me: 0, deliver: tick + 1 });
                    } else if m.mt == 1 {
                        if role[m.dst] == 1 && m.mterm == term[m.dst] && m.ma == 1 {
                            votes_got[m.dst] += 1;
                            if votes_got[m.dst] >= 3 {
                                role[m.dst] = 2;
                                cur_leader = m.dst as i32;
                                for p in 0..N_NODES {
                                    next_idx[m.dst * N_NODES + p] = log_len[m.dst];
                                    match_idx[m.dst * N_NODES + p] = if p == m.dst { log_len[m.dst] as i32 - 1 } else { 0 };
                                }
                            }
                        }
                    } else if m.mt == 2 {
                        let mut ok = 0;
                        let mut ack_idx = log_len[m.dst] as i32 - 1;
                        if m.mterm >= term[m.dst] {
                            role[m.dst] = 0;
                            elec_timer[m.dst] = 12 + ((m.dst as i32 * 5 + (tick & 7)) % 8);
                            let mau = m.ma as usize;
                            if mau < log_len[m.dst] && log_term[m.dst * MAX_LOG + mau] == m.mb {
                                ok = 1;
                                if m.mc > 0 {
                                    let ni_idx = mau + 1;
                                    if ni_idx < MAX_LOG {
                                        log_term[m.dst * MAX_LOG + ni_idx] = m.mc;
                                        log_cmd[m.dst * MAX_LOG + ni_idx] = m.md;
                                        log_len[m.dst] = ni_idx + 1;
                                    }
                                    ack_idx = (mau + 1) as i32;
                                } else {
                                    ack_idx = m.ma;
                                }
                                let new_c = m.me.min(log_len[m.dst] as i32 - 1);
                                if new_c > commit_idx[m.dst] { commit_idx[m.dst] = new_c; }
                            } else if mau < log_len[m.dst] {
                                ack_idx = m.ma;
                            }
                        }
                        enqueue(&mut msgs, Msg { mt: 3, src: m.dst, dst: m.src, mterm: term[m.dst], ma: ok, mb: ack_idx, mc: 0, md: 0, me: 0, deliver: tick + 1 });
                    } else if role[m.dst] == 2 && m.mterm == term[m.dst] {
                        let idx_p = m.dst * N_NODES + m.src;
                        if m.ma == 1 {
                            if m.mb > match_idx[idx_p] { match_idx[idx_p] = m.mb; }
                            let mbu = (m.mb + 1) as usize;
                            if mbu > next_idx[idx_p] { next_idx[idx_p] = mbu; }
                            for nn in ((commit_idx[m.dst] + 1)..(log_len[m.dst] as i32)).rev() {
                                if log_term[m.dst * MAX_LOG + nn as usize] == term[m.dst] {
                                    let cnt = (0..N_NODES).filter(|&p| match_idx[m.dst * N_NODES + p] >= nn).count();
                                    if cnt >= 3 {
                                        commit_idx[m.dst] = nn;
                                        break;
                                    }
                                }
                            }
                        } else if m.mb > 0 && (m.mb as usize) < next_idx[idx_p] {
                            next_idx[idx_p] = m.mb as usize;
                        } else if next_idx[idx_p] > 1 {
                            next_idx[idx_p] -= 1;
                        }
                    }
                }
            }
        }
        for nd in 0..N_NODES {
            if role[nd] == 2 {
                for p in 0..N_NODES {
                    if p != nd {
                        let nx = next_idx[nd * N_NODES + p];
                        let pi = nx - 1;
                        let pt = log_term[nd * MAX_LOG + pi];
                        let (et, ec) = if nx < log_len[nd] { (log_term[nd * MAX_LOG + nx], log_cmd[nd * MAX_LOG + nx]) } else { (0, 0) };
                        enqueue(&mut msgs, Msg { mt: 2, src: nd, dst: p, mterm: term[nd], ma: pi as i32, mb: pt, mc: et, md: ec, me: commit_idx[nd], deliver: tick + 1 });
                    }
                }
            } else {
                elec_timer[nd] -= 1;
                if elec_timer[nd] <= 0 {
                    term[nd] += 1;
                    role[nd] = 1;
                    voted_for[nd] = nd as i32;
                    votes_got[nd] = 1;
                    elec_timer[nd] = 25 + ((nd as i32 * 5 + (tick & 7)) % 9);
                    let li = log_len[nd] - 1;
                    let lt = log_term[nd * MAX_LOG + li];
                    for p in 0..N_NODES {
                        if p != nd {
                            enqueue(&mut msgs, Msg { mt: 0, src: nd, dst: p, mterm: term[nd], ma: li as i32, mb: lt, mc: 0, md: 0, me: 0, deliver: tick + 1 });
                        }
                    }
                }
            }
            while last_applied[nd] < commit_idx[nd] {
                last_applied[nd] += 1;
                let ai = last_applied[nd] as usize;
                let cmd = log_cmd[nd * MAX_LOG + ai];
                let (op, rem) = (cmd / 640000, cmd % 640000);
                let (key, val) = ((rem / 10000) as usize, rem % 10000);
                let kidx = nd * 64 + key;
                if op == 0 { kv[kidx] = val; }
                else if op == 1 { kv[kidx] = (kv[kidx] + val) % 1_000_000; }
                else { kv[kidx] ^= val; }
                total_committed += 1;
                ck = (ck * 31 + (nd * 7 + ai) as i64 + kv[kidx]) % mod_v;
            }
        }
    }
    println!("{total_committed}\n{ck}");
}
