use std::sync::mpsc::{sync_channel, Receiver, SyncSender};
use std::thread;

const MOD_V: i64 = 1_000_000_007;

fn worker(rx: Receiver<i64>, res_tx: SyncSender<i64>) {
    const N_ST: usize = 128;
    const ROWS: usize = 49152;
    let mut st_min = [99999i64; N_ST];
    let mut st_max = [-99999i64; N_ST];
    let mut st_sum = [0i64; N_ST];
    let mut st_cnt = [0i64; N_ST];
    let mut line = [0u8; 16];

    while let Ok(tid) = rx.recv() {
        if tid < 0 {
            return;
        }
        st_min.fill(99999);
        st_max.fill(-99999);
        st_sum.fill(0);
        st_cnt.fill(0);

        let mut rng = (tid + 1) * 1000003 + 77777;
        for _ in 0..ROWS {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let sid = ((rng >> 8) & 127) as usize;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let t_val = (rng % 999) - 499;

            line[0] = b'S';
            line[1] = b'0' + (sid / 100) as u8;
            line[2] = b'0' + ((sid / 10) % 10) as u8;
            line[3] = b'0' + (sid % 10) as u8;
            line[4] = b';';
            let mut slen = 5usize;
            let tv = if t_val < 0 {
                line[slen] = b'-';
                slen += 1;
                -t_val
            } else {
                t_val
            };
            let (whole, frac) = (tv / 10, tv % 10);
            if whole >= 10 {
                line[slen] = b'0' + (whole / 10) as u8;
                slen += 1;
            }
            line[slen] = b'0' + (whole % 10) as u8;
            line[slen + 1] = b'.';
            line[slen + 2] = b'0' + frac as u8;
            line[slen + 3] = b'\n';

            let mut pos = 1usize;
            let mut psid = 0usize;
            while line[pos] != b';' {
                psid = psid * 10 + (line[pos] - b'0') as usize;
                pos += 1;
            }
            pos += 1;
            let neg = if line[pos] == b'-' {
                pos += 1;
                true
            } else {
                false
            };
            let mut ptemp = 0i64;
            while line[pos] != b'\n' {
                let b = line[pos];
                if b != b'.' {
                    ptemp = ptemp * 10 + (b - b'0') as i64;
                }
                pos += 1;
            }
            if neg {
                ptemp = -ptemp;
            }
            if ptemp < st_min[psid] { st_min[psid] = ptemp; }
            if ptemp > st_max[psid] { st_max[psid] = ptemp; }
            st_sum[psid] += ptemp;
            st_cnt[psid] += 1;
        }

        let mut lh = tid + 1;
        for s in 0..N_ST {
            if st_cnt[s] > 0 {
                let mn_m = ((st_min[s] % MOD_V) + MOD_V) % MOD_V;
                let sm_m = ((st_sum[s] % MOD_V) + MOD_V) % MOD_V;
                let mx_m = ((st_max[s] % MOD_V) + MOD_V) % MOD_V;
                lh = (lh * 131 + mn_m + sm_m * 3 + mx_m * 7 + st_cnt[s] * 13) % MOD_V;
            }
        }
        let _ = res_tx.send(lh * 128 + tid);
    }
}

fn main() {
    const N_WORKERS: usize = 8;
    const N_CHUNKS: usize = 64;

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
    for tid in 0..N_CHUNKS {
        job_txs[tid & 7].send(tid as i64).unwrap();
    }
    for w in 0..N_WORKERS {
        job_txs[w].send(-1).unwrap();
    }
    let mut slot_hash = [0i64; N_CHUNKS];
    for _ in 0..N_CHUNKS {
        let packed = res_rx.recv().unwrap();
        slot_hash[(packed & 127) as usize] = packed >> 7;
    }
    for h in handles {
        let _ = h.join();
    }
    let mut ck = 0i64;
    for tid in 0..N_CHUNKS {
        ck = (ck * 31 + slot_hash[tid]) % MOD_V;
    }
    println!("{}\n{}", N_CHUNKS * 49152, ck);
}
