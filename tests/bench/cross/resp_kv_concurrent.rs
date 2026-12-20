use std::sync::mpsc::{sync_channel, Receiver, SyncSender};
use std::thread;

const MOD_V: i64 = 1_000_000_007;

fn append_int_bytes(buf: &mut [u8], pos: usize, val: i64) -> usize {
    let mut p = pos;
    let mut v = val;
    if v == 0 {
        buf[p] = b'0';
        return p + 1;
    }
    if v < 0 {
        buf[p] = b'-';
        p += 1;
        v = -v;
    }
    let mut div = 1i64;
    while v / div >= 10 {
        div *= 10;
    }
    while div > 0 {
        buf[p] = b'0' + (v / div) as u8;
        p += 1;
        v %= div;
        div /= 10;
    }
    p
}

fn worker(rx: Receiver<i64>, res_tx: SyncSender<i64>) {
    const N_CMDS: usize = 20480;
    const HT_CAP: usize = 1024;
    let mut ht_state = [0u8; HT_CAP];
    let mut ht_key = [0i64; HT_CAP];
    let mut ht_val = [0i64; HT_CAP];
    let mut cmd_buf = [0u8; 64];
    let mut resp_buf = [0u8; 64];

    while let Ok(tid) = rx.recv() {
        if tid < 0 {
            return;
        }
        ht_state.fill(0);
        ht_key.fill(0);
        ht_val.fill(0);

        let mut rng = (tid + 1) * 1000003 + 314159;
        let mut lh = tid + 1;
        for _ in 0..N_CMDS {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let op = (rng >> 8) & 3;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let kid = (rng >> 8) & 511;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let val = (rng >> 8) % 100000;

            let mut cp = 0usize;
            cmd_buf[cp] = b'*';
            cmd_buf[cp + 1] = if op == 0 { b'3' } else { b'2' };
            cmd_buf[cp + 2] = b'\r';
            cmd_buf[cp + 3] = b'\n';
            cp += 4;
            if op == 0 {
                cmd_buf[cp..cp + 9].copy_from_slice(b"$3\r\nSET\r\n"); cp += 9;
            } else if op == 1 {
                cmd_buf[cp..cp + 9].copy_from_slice(b"$3\r\nGET\r\n"); cp += 9;
            } else if op == 2 {
                cmd_buf[cp..cp + 10].copy_from_slice(b"$4\r\nINCR\r\n"); cp += 10;
            } else {
                cmd_buf[cp..cp + 9].copy_from_slice(b"$3\r\nDEL\r\n"); cp += 9;
            }
            cmd_buf[cp..cp + 5].copy_from_slice(b"$4\r\nK");
            cmd_buf[cp + 5] = b'0' + (kid / 100) as u8;
            cmd_buf[cp + 6] = b'0' + ((kid / 10) % 10) as u8;
            cmd_buf[cp + 7] = b'0' + (kid % 10) as u8;
            cmd_buf[cp + 8] = b'\r';
            cmd_buf[cp + 9] = b'\n';
            cp += 10;
            if op == 0 {
                cmd_buf[cp..cp + 4].copy_from_slice(b"$5\r\n");
                cmd_buf[cp + 4] = b'0' + (val / 10000) as u8;
                cmd_buf[cp + 5] = b'0' + ((val / 1000) % 10) as u8;
                cmd_buf[cp + 6] = b'0' + ((val / 100) % 10) as u8;
                cmd_buf[cp + 7] = b'0' + ((val / 10) % 10) as u8;
                cmd_buf[cp + 8] = b'0' + (val % 10) as u8;
                cmd_buf[cp + 9] = b'\r';
                cmd_buf[cp + 10] = b'\n';
            }

            let mut p = 1usize;
            let argc = (cmd_buf[p] - b'0') as usize;
            p += 4;
            let cmd_len = (cmd_buf[p] - b'0') as usize;
            p += 3;
            let cmd_c0 = cmd_buf[p];
            p += cmd_len + 3;
            let key_len = (cmd_buf[p] - b'0') as usize;
            p += 3;
            let mut kh = 2166136261i64;
            let k_end = p + key_len;
            while p < k_end {
                kh = ((kh ^ cmd_buf[p] as i64) * 16777619) & 2147483647;
                p += 1;
            }
            p += 2;
            let mut pval = 0i64;
            if argc == 3 {
                p += 1;
                let mut vlen = 0usize;
                while cmd_buf[p] != b'\r' {
                    vlen = vlen * 10 + (cmd_buf[p] - b'0') as usize;
                    p += 1;
                }
                p += 2;
                let vend = p + vlen;
                while p < vend {
                    pval = pval * 10 + (cmd_buf[p] - b'0') as i64;
                    p += 1;
                }
            }

            let mut slot = (kh & 1023) as usize;
            let mut first_tomb: i32 = -1;
            let mut found: i32 = -1;
            for _ in 0..HT_CAP {
                let st = ht_state[slot];
                if st == 0 {
                    break;
                } else if st == 2 {
                    if first_tomb == -1 { first_tomb = slot as i32; }
                } else if ht_key[slot] == kh {
                    found = slot as i32;
                    break;
                }
                slot = (slot + 1) & 1023;
            }

            let mut rp = 0usize;
            if cmd_c0 == b'S' {
                let dst = if found != -1 {
                    found as usize
                } else {
                    let d = if first_tomb != -1 { first_tomb as usize } else { slot };
                    ht_state[d] = 1;
                    ht_key[d] = kh;
                    d
                };
                ht_val[dst] = pval;
                resp_buf[..5].copy_from_slice(b"+OK\r\n");
                rp = 5;
            } else if cmd_c0 == b'G' {
                if found == -1 {
                    resp_buf[..5].copy_from_slice(b"$-1\r\n");
                    rp = 5;
                } else {
                    let gv = ht_val[found as usize];
                    resp_buf[0] = b'$';
                    let mut nd = 1i64;
                    let mut tmp_v = gv.abs();
                    while tmp_v >= 10 {
                        nd += 1;
                        tmp_v /= 10;
                    }
                    let lp = append_int_bytes(&mut resp_buf, 1, nd);
                    resp_buf[lp] = b'\r';
                    resp_buf[lp + 1] = b'\n';
                    rp = append_int_bytes(&mut resp_buf, lp + 2, gv);
                    resp_buf[rp] = b'\r';
                    resp_buf[rp + 1] = b'\n';
                    rp += 2;
                }
            } else if cmd_c0 == b'I' {
                let dst = if found != -1 {
                    found as usize
                } else {
                    let d = if first_tomb != -1 { first_tomb as usize } else { slot };
                    ht_state[d] = 1;
                    ht_key[d] = kh;
                    ht_val[d] = 0;
                    d
                };
                ht_val[dst] += 1;
                resp_buf[0] = b':';
                rp = append_int_bytes(&mut resp_buf, 1, ht_val[dst]);
                resp_buf[rp] = b'\r';
                resp_buf[rp + 1] = b'\n';
                rp += 2;
            } else {
                let mut deleted = 0u8;
                if found != -1 {
                    ht_state[found as usize] = 2;
                    deleted = 1;
                }
                resp_buf[0] = b':';
                resp_buf[1] = b'0' + deleted;
                resp_buf[2] = b'\r';
                resp_buf[3] = b'\n';
                rp = 4;
            }

            let mut rh = rp as i64;
            for &b in &resp_buf[..rp] {
                rh = (rh * 37 + b as i64) % MOD_V;
            }
            lh = (lh * 131 + rh) % MOD_V;
        }
        let _ = res_tx.send(lh * 128 + tid);
    }
}

fn main() {
    const N_WORKERS: usize = 8;
    const N_BATCHES: usize = 64;

    let mut job_txs = Vec::with_capacity(N_WORKERS);
    let mut job_rxs = Vec::with_capacity(N_WORKERS);
    for _ in 0..N_WORKERS {
        let (tx, rx) = sync_channel::<i64>(16);
        job_txs.push(tx);
        job_rxs.push(Some(rx));
    }
    let (res_tx, res_rx) = sync_channel::<i64>(64);
    let mut handles = Vec::with_capacity(N_WORKERS);
    for w in 0..N_WORKERS {
        let rx = job_rxs[w].take().unwrap();
        let rtx = res_tx.clone();
        handles.push(thread::spawn(move || worker(rx, rtx)));
    }
    for tid in 0..N_BATCHES {
        job_txs[tid & 7].send(tid as i64).unwrap();
    }
    for w in 0..N_WORKERS {
        job_txs[w].send(-1).unwrap();
    }
    let mut slot_hash = [0i64; N_BATCHES];
    for _ in 0..N_BATCHES {
        let packed = res_rx.recv().unwrap();
        slot_hash[(packed & 127) as usize] = packed >> 7;
    }
    for h in handles {
        let _ = h.join();
    }
    let mut ck = 0i64;
    for tid in 0..N_BATCHES {
        ck = (ck * 31 + slot_hash[tid]) % MOD_V;
    }
    println!("{}\n{}", N_BATCHES * 20480, ck);
}
