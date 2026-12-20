struct ChessState {
    board: [i32; 64],
    zob: Vec<i64>,
    tt_key: Vec<i64>,
    tt_val: Vec<i32>,
    tt_depth: Vec<i32>,
    tt_flag: Vec<i32>,
    tt_move: Vec<i32>,
    mv_buf: Vec<i32>,
    pval: [i32; 7],
    nodes: i64,
    hash: i64,
}

const K_DR: [isize; 8] = [-2, -2, -1, -1, 1, 1, 2, 2];
const K_DF: [isize; 8] = [-1, 1, -2, 2, -2, 2, -1, 1];
const S_DR: [isize; 8] = [-1, 1, 0, 0, -1, -1, 1, 1];
const S_DF: [isize; 8] = [0, 0, -1, 1, -1, 1, -1, 1];

impl ChessState {
    fn new() -> Self {
        let mut zob = Vec::with_capacity(13 * 64);
        let mut rng: i64 = 88776655;
        for _ in 0..13 * 64 {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let hi = rng;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let lo = rng;
            zob.push(((hi & 1073741823) << 31) | lo);
        }
        Self {
            board: [0; 64],
            zob,
            tt_key: vec![0; 16384],
            tt_val: vec![0; 16384],
            tt_depth: vec![-1; 16384],
            tt_flag: vec![0; 16384],
            tt_move: vec![0; 16384],
            mv_buf: vec![0; 16 * 128],
            pval: [0, 100, 320, 330, 500, 900, 20000],
            nodes: 0,
            hash: 0,
        }
    }
}

fn eval_board(cs: &ChessState, stm: i32) -> i32 {
    let mut sc = 0i32;
    for sq in 0..64 {
        let p = cs.board[sq];
        if p != 0 {
            let (r, f) = ((sq >> 3) as i32, (sq & 7) as i32);
            let cr = if r > 3 { 7 - r } else { r };
            let cf = if f > 3 { 7 - f } else { f };
            let center = (cr + cf) * 4;
            if p > 0 {
                sc += cs.pval[p as usize] + center;
                if p == 1 { sc += (7 - r) * 5; }
            } else {
                let ap = -p;
                sc -= cs.pval[ap as usize] + center;
                if ap == 1 { sc -= r * 5; }
            }
        }
    }
    sc * stm
}

fn gen_moves(cs: &mut ChessState, ply: usize, stm: i32, caps_only: bool, tt_mv: i32) -> usize {
    let base = ply * 128;
    let mut cnt = 0usize;
    for sq in 0..64usize {
        let p = cs.board[sq];
        if (stm == 1 && p > 0) || (stm == -1 && p < 0) {
            let ap = p * stm;
            let (r, f) = ((sq >> 3) as isize, (sq & 7) as isize);
            if ap == 1 {
                let dr = if stm == 1 { -1 } else { 1 };
                let nr = r + dr;
                if (0..8).contains(&nr) {
                    if !caps_only {
                        let tsq = (nr * 8 + f) as usize;
                        if cs.board[tsq] == 0 {
                            let mut sc = if nr == 0 || nr == 7 { 800 } else { 10 };
                            let mv = ((sq << 6) | tsq) as i32;
                            if mv == tt_mv { sc += 10000; }
                            cs.mv_buf[base + cnt] = (sc << 16) | mv;
                            cnt += 1;
                            if (stm == 1 && r == 6) || (stm == -1 && r == 1) {
                                let tsq2 = ((r + dr * 2) * 8 + f) as usize;
                                if cs.board[tsq2] == 0 {
                                    let mv2 = ((sq << 6) | tsq2) as i32;
                                    let sc2 = 15 + if mv2 == tt_mv { 10000 } else { 0 };
                                    cs.mv_buf[base + cnt] = (sc2 << 16) | mv2;
                                    cnt += 1;
                                }
                            }
                        }
                    }
                    for df in [-1isize, 1isize] {
                        let nf = f + df;
                        if (0..8).contains(&nf) {
                            let tsq = (nr * 8 + nf) as usize;
                            let tp = cs.board[tsq];
                            if tp * stm < 0 {
                                let mv = ((sq << 6) | tsq) as i32;
                                let sc = 1000 + cs.pval[(-tp * stm) as usize] - 10 + if mv == tt_mv { 10000 } else { 0 };
                                cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                cnt += 1;
                            }
                        }
                    }
                }
            } else if ap == 2 {
                for k in 0..8 {
                    let (nr, nf) = (r + K_DR[k], f + K_DF[k]);
                    if (0..8).contains(&nr) && (0..8).contains(&nf) {
                        let tsq = (nr * 8 + nf) as usize;
                        let tp = cs.board[tsq];
                        let mv = ((sq << 6) | tsq) as i32;
                        if tp == 0 && !caps_only {
                            let sc = 25 + if mv == tt_mv { 10000 } else { 0 };
                            cs.mv_buf[base + cnt] = (sc << 16) | mv;
                            cnt += 1;
                        } else if tp * stm < 0 {
                            let sc = 1000 + cs.pval[(-tp * stm) as usize] - 32 + if mv == tt_mv { 10000 } else { 0 };
                            cs.mv_buf[base + cnt] = (sc << 16) | mv;
                            cnt += 1;
                        }
                    }
                }
            } else if ap == 6 {
                for dr in -1..=1 {
                    for df in -1..=1 {
                        if dr != 0 || df != 0 {
                            let (nr, nf) = (r + dr, f + df);
                            if (0..8).contains(&nr) && (0..8).contains(&nf) {
                                let tsq = (nr * 8 + nf) as usize;
                                let tp = cs.board[tsq];
                                let mv = ((sq << 6) | tsq) as i32;
                                if tp == 0 && !caps_only {
                                    let sc = 5 + if mv == tt_mv { 10000 } else { 0 };
                                    cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                    cnt += 1;
                                } else if tp * stm < 0 {
                                    let sc = 1000 + cs.pval[(-tp * stm) as usize] - 200 + if mv == tt_mv { 10000 } else { 0 };
                                    cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                    cnt += 1;
                                }
                            }
                        }
                    }
                }
            } else {
                let d_beg = if ap == 3 { 4 } else { 0 };
                let d_end = if ap == 4 { 4 } else { 8 };
                for d in d_beg..d_end {
                    let (dr, df) = (S_DR[d], S_DF[d]);
                    let (mut nr, mut nf) = (r + dr, f + df);
                    while (0..8).contains(&nr) && (0..8).contains(&nf) {
                        let tsq = (nr * 8 + nf) as usize;
                        let tp = cs.board[tsq];
                        let mv = ((sq << 6) | tsq) as i32;
                        if tp == 0 {
                            if !caps_only {
                                let sc = 20 + if mv == tt_mv { 10000 } else { 0 };
                                cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                cnt += 1;
                            }
                            nr += dr;
                            nf += df;
                        } else {
                            if tp * stm < 0 {
                                let sc = 1000 + cs.pval[(-tp * stm) as usize] - ap * 10 + if mv == tt_mv { 10000 } else { 0 };
                                cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                cnt += 1;
                            }
                            break;
                        }
                    }
                }
            }
        }
    }
    cnt
}

fn qsearch(cs: &mut ChessState, ply: usize, mut alpha: i32, beta: i32, stm: i32) -> i32 {
    cs.nodes += 1;
    let stand_pat = eval_board(cs, stm);
    if stand_pat >= beta { return beta; }
    if stand_pat > alpha { alpha = stand_pat; }
    if ply >= 12 { return alpha; }
    let cnt = gen_moves(cs, ply, stm, true, 0);
    let base = ply * 128;
    for i in 0..cnt {
        let mut best_j = i;
        let mut best_s = cs.mv_buf[base + i];
        for j in (i + 1)..cnt {
            if cs.mv_buf[base + j] > best_s {
                best_s = cs.mv_buf[base + j];
                best_j = j;
            }
        }
        cs.mv_buf.swap(base + best_j, base + i);
        let mv = best_s & 4095;
        let (from_sq, to_sq) = ((mv >> 6) as usize, (mv & 63) as usize);
        let (mover, cap) = (cs.board[from_sq], cs.board[to_sq]);
        if cap == 6 || cap == -6 { return 19000 - ply as i32; }
        let old_h = cs.hash;
        let new_p = if (mover == 1 && (to_sq >> 3) == 0) || (mover == -1 && (to_sq >> 3) == 7) { 5 * stm } else { mover };
        cs.board[from_sq] = 0;
        cs.board[to_sq] = new_p;
        cs.hash = old_h ^ cs.zob[(mover + 6) as usize * 64 + from_sq] ^ cs.zob[(cap + 6) as usize * 64 + to_sq] ^ cs.zob[(new_p + 6) as usize * 64 + to_sq];
        let score = -qsearch(cs, ply + 1, -beta, -alpha, -stm);
        cs.board[from_sq] = mover;
        cs.board[to_sq] = cap;
        cs.hash = old_h;
        if score >= beta { return beta; }
        if score > alpha { alpha = score; }
    }
    alpha
}

fn alphabeta(cs: &mut ChessState, ply: usize, depth: i32, mut alpha: i32, mut beta: i32, stm: i32) -> i32 {
    if depth <= 0 { return qsearch(cs, ply, alpha, beta, stm); }
    cs.nodes += 1;
    let orig_alpha = alpha;
    let key = cs.hash ^ (stm as i64 + 2);
    let idx = (key & 16383) as usize;
    let mut tt_mv = 0i32;
    if cs.tt_flag[idx] != 0 && cs.tt_key[idx] == key {
        tt_mv = cs.tt_move[idx];
        if cs.tt_depth[idx] >= depth {
            let (tv, tf) = (cs.tt_val[idx], cs.tt_flag[idx]);
            if tf == 1 { return tv; }
            if tf == 2 && tv > alpha { alpha = tv; }
            if tf == 3 && tv < beta { beta = tv; }
            if alpha >= beta { return tv; }
        }
    }
    let cnt = gen_moves(cs, ply, stm, false, tt_mv);
    if cnt == 0 { return 0; }
    let base = ply * 128;
    let (mut best_val, mut best_mv) = (-50000i32, 0i32);
    for i in 0..cnt {
        let mut best_j = i;
        let mut best_s = cs.mv_buf[base + i];
        for j in (i + 1)..cnt {
            if cs.mv_buf[base + j] > best_s {
                best_s = cs.mv_buf[base + j];
                best_j = j;
            }
        }
        cs.mv_buf.swap(base + best_j, base + i);
        let mv = best_s & 4095;
        let (from_sq, to_sq) = ((mv >> 6) as usize, (mv & 63) as usize);
        let (mover, cap) = (cs.board[from_sq], cs.board[to_sq]);
        if cap == 6 || cap == -6 { return 19000 - ply as i32; }
        let old_h = cs.hash;
        let new_p = if (mover == 1 && (to_sq >> 3) == 0) || (mover == -1 && (to_sq >> 3) == 7) { 5 * stm } else { mover };
        cs.board[from_sq] = 0;
        cs.board[to_sq] = new_p;
        cs.hash = old_h ^ cs.zob[(mover + 6) as usize * 64 + from_sq] ^ cs.zob[(cap + 6) as usize * 64 + to_sq] ^ cs.zob[(new_p + 6) as usize * 64 + to_sq];
        let score = -alphabeta(cs, ply + 1, depth - 1, -beta, -alpha, -stm);
        cs.board[from_sq] = mover;
        cs.board[to_sq] = cap;
        cs.hash = old_h;
        if score > best_val { best_val = score; best_mv = mv; }
        if score > alpha { alpha = score; }
        if alpha >= beta { break; }
    }
    cs.tt_key[idx] = key;
    cs.tt_val[idx] = best_val;
    cs.tt_depth[idx] = depth;
    cs.tt_flag[idx] = if best_val <= orig_alpha { 3 } else if best_val >= beta { 2 } else { 1 };
    cs.tt_move[idx] = best_mv;
    best_val
}

fn setup_position(cs: &mut ChessState, pos_id: i64) {
    cs.board.fill(0);
    cs.board[60] = 6;
    cs.board[4] = -6;
    let mut rng: i64 = 1000003 + pos_id * 97777;
    let w_pcs = [4i32, 4, 5, 3, 2];
    for &p in &w_pcs {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let mut wsq = 32 + (rng % 32) as usize;
        while cs.board[wsq] != 0 { wsq = 32 + ((wsq + 1) % 32); }
        cs.board[wsq] = p;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let mut bsq = (rng % 32) as usize;
        while cs.board[bsq] != 0 { bsq = (bsq + 1) % 32; }
        cs.board[bsq] = -p;
    }
    for _ in 0..5 {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let mut wsq = 32 + (rng % 24) as usize;
        while cs.board[wsq] != 0 { wsq = 32 + ((wsq + 1) % 24); }
        cs.board[wsq] = 1;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let mut bsq = 8 + (rng % 24) as usize;
        while cs.board[bsq] != 0 { bsq = 8 + ((bsq + 1) % 24); }
        cs.board[bsq] = -1;
    }
    let mut h = 0i64;
    for i in 0..64 {
        h ^= cs.zob[(cs.board[i] + 6) as usize * 64 + i];
    }
    cs.hash = h;
}

fn main() {
    let mod_v: i64 = 1_000_000_007;
    let mut cs = ChessState::new();
    let mut ck: i64 = 0;
    for pos in 0..6 {
        cs.tt_flag.fill(0);
        cs.tt_depth.fill(-1);
        setup_position(&mut cs, pos);
        let score = alphabeta(&mut cs, 0, 4, -40000, 40000, 1);
        let best_mv = cs.tt_move[((cs.hash ^ 3) & 16383) as usize];
        ck = (ck * 31 + (score as i64 + 50000) * 17 + best_mv as i64) % mod_v;
    }
    println!("{}\n{}", cs.nodes, ck);
}
