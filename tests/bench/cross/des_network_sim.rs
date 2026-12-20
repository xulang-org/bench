fn heap_less(ev_t: &[i64], ev_id: &[i64], i: usize, j: usize) -> bool {
    if ev_t[i] != ev_t[j] {
        ev_t[i] < ev_t[j]
    } else {
        ev_id[i] < ev_id[j]
    }
}

fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n_nodes = 32usize;
    let n_pkts = 65000i64;
    let max_ev = 65536usize;

    let mut link_free = vec![0i64; n_nodes * 4];
    let mut ev_t = vec![0i64; max_ev];
    let mut ev_id = vec![0i64; max_ev];
    let mut ev_node = vec![0usize; max_ev];
    let mut ev_dst = vec![0usize; max_ev];
    let mut ev_hops = vec![0i64; max_ev];
    let mut hsz = 0usize;

    macro_rules! push_ev {
        ($t:expr, $id:expr, $nd:expr, $dst:expr, $hops:expr) => {{
            let mut idx = hsz;
            ev_t[idx] = $t;
            ev_id[idx] = $id;
            ev_node[idx] = $nd;
            ev_dst[idx] = $dst;
            ev_hops[idx] = $hops;
            hsz += 1;
            while idx > 0 {
                let par = (idx - 1) / 2;
                if !heap_less(&ev_t, &ev_id, idx, par) {
                    break;
                }
                ev_t.swap(par, idx);
                ev_id.swap(par, idx);
                ev_node.swap(par, idx);
                ev_dst.swap(par, idx);
                ev_hops.swap(par, idx);
                idx = par;
            }
        }};
    }

    let mut rng: i64 = 123987456;
    for i in 0..32usize {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let dst = (i + 5 + (rng % 27) as usize) & 31;
        push_ev!((i as i64 * 7) + (rng & 15), i as i64, i, dst, 0);
    }

    let mut next_pid: i64 = 32;
    let (mut delivered, mut total_hops, mut ck) = (0i64, 0i64, 0i64);

    while hsz > 0 {
        let (now, id, cur, dst, hops) = (ev_t[0], ev_id[0], ev_node[0], ev_dst[0], ev_hops[0]);
        hsz -= 1;
        if hsz > 0 {
            ev_t[0] = ev_t[hsz];
            ev_id[0] = ev_id[hsz];
            ev_node[0] = ev_node[hsz];
            ev_dst[0] = ev_dst[hsz];
            ev_hops[0] = ev_hops[hsz];
            let mut p = 0;
            loop {
                let lch = p * 2 + 1;
                if lch >= hsz { break; }
                let mut sm = lch;
                let rch = lch + 1;
                if rch < hsz && heap_less(&ev_t, &ev_id, rch, lch) {
                    sm = rch;
                }
                if !heap_less(&ev_t, &ev_id, sm, p) { break; }
                ev_t.swap(p, sm);
                ev_id.swap(p, sm);
                ev_node.swap(p, sm);
                ev_dst.swap(p, sm);
                ev_hops.swap(p, sm);
                p = sm;
            }
        }

        if hops == 0 && next_pid < n_pkts {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let ndst = (cur + 3 + (rng % 29) as usize) & 31;
            let dt = 8 + ((rng >> 8) & 15);
            push_ev!(now + dt, next_pid, cur, ndst, 0);
            next_pid += 1;
        }

        if cur == dst {
            delivered += 1;
            total_hops += hops;
            ck = (ck * 31 + id + hops * 17 + (now & 4095)) % mod_v;
        } else {
            let (cr, cc, dr, dc) = (cur >> 3, cur & 7, dst >> 3, dst & 7);
            let (dir, nxt) = if cc < dc {
                (3, cur + 1)
            } else if cc > dc {
                (2, cur - 1)
            } else if cr < dr {
                (1, cur + 8)
            } else {
                (0, cur - 8)
            };
            let lidx = cur * 4 + dir;
            let tx_start = link_free[lidx].max(now);
            let tx_done = tx_start + 3 + (id & 3);
            link_free[lidx] = tx_done;
            push_ev!(tx_done + 5, id, nxt, dst, hops + 1);
        }
    }
    println!("{delivered}\n{}", (ck * 13 + total_hops) % mod_v);
}
