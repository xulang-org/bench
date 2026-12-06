struct FlexTree {
    dir: Vec<i64>,
    wrap: Vec<i64>,
    grow: Vec<i64>,
    shrink: Vec<i64>,
    basis: Vec<i64>,
    min_w: Vec<i64>,
    max_w: Vec<i64>,
    min_h: Vec<i64>,
    max_h: Vec<i64>,
    pad: Vec<i64>,
    gap: Vec<i64>,
    pref_w: Vec<i64>,
    pref_h: Vec<i64>,
    first_ch: Vec<i32>,
    next_sib: Vec<i32>,
    meas_w: Vec<i64>,
    meas_h: Vec<i64>,
    out_x: Vec<i64>,
    out_y: Vec<i64>,
    out_w: Vec<i64>,
    out_h: Vec<i64>,
}

impl FlexTree {
    fn new(n: usize) -> Self {
        Self {
            dir: vec![0; n],
            wrap: vec![0; n],
            grow: vec![0; n],
            shrink: vec![256; n],
            basis: vec![-1; n],
            min_w: vec![0; n],
            max_w: vec![1_000_000; n],
            min_h: vec![0; n],
            max_h: vec![1_000_000; n],
            pad: vec![0; n],
            gap: vec![0; n],
            pref_w: vec![0; n],
            pref_h: vec![0; n],
            first_ch: vec![-1; n],
            next_sib: vec![-1; n],
            meas_w: vec![0; n],
            meas_h: vec![0; n],
            out_x: vec![0; n],
            out_y: vec![0; n],
            out_w: vec![0; n],
            out_h: vec![0; n],
        }
    }
}

#[inline]
fn clamp_v(v: i64, lo: i64, hi: i64) -> i64 {
    if v < lo { lo } else if v > hi { hi } else { v }
}

fn measure_pass(ft: &mut FlexTree, post_order: &[usize]) {
    for &u in post_order {
        let fc = ft.first_ch[u];
        if fc == -1 {
            ft.meas_w[u] = clamp_v(ft.pref_w[u], ft.min_w[u], ft.max_w[u]);
            ft.meas_h[u] = clamp_v(ft.pref_h[u], ft.min_h[u], ft.max_h[u]);
        } else {
            let is_row = ft.dir[u] == 0;
            let g = ft.gap[u];
            let p2 = ft.pad[u] * 2;
            let (mut main_sum, mut cross_max, mut cnt) = (0i64, 0i64, 0i64);
            let mut ch = fc;
            while ch != -1 {
                let cu = ch as usize;
                let (cw, ch_h) = (ft.meas_w[cu], ft.meas_h[cu]);
                if is_row {
                    main_sum += cw;
                    if ch_h > cross_max { cross_max = ch_h; }
                } else {
                    main_sum += ch_h;
                    if cw > cross_max { cross_max = cw; }
                }
                cnt += 1;
                ch = ft.next_sib[cu];
            }
            if cnt > 1 { main_sum += g * (cnt - 1); }
            let mut rw = if is_row { main_sum + p2 } else { cross_max + p2 };
            let mut rh = if is_row { cross_max + p2 } else { main_sum + p2 };
            if ft.pref_w[u] > 0 { rw = ft.pref_w[u]; }
            if ft.pref_h[u] > 0 { rh = ft.pref_h[u]; }
            ft.meas_w[u] = clamp_v(rw, ft.min_w[u], ft.max_w[u]);
            ft.meas_h[u] = clamp_v(rh, ft.min_h[u], ft.max_h[u]);
        }
    }
}

fn layout_pass(ft: &mut FlexTree, pre_order: &[usize], ch_buf: &mut [usize], base_buf: &mut [i64]) {
    for &u in pre_order {
        let fc = ft.first_ch[u];
        if fc == -1 { continue; }
        let is_row = ft.dir[u] == 0;
        let do_wrap = ft.wrap[u] == 1;
        let (pad, g) = (ft.pad[u], ft.gap[u]);
        let inner_w = (ft.out_w[u] - pad * 2).max(0);
        let inner_h = (ft.out_h[u] - pad * 2).max(0);
        let (avail_main, avail_cross) = if is_row { (inner_w, inner_h) } else { (inner_h, inner_w) };

        let mut cnt = 0usize;
        let mut ch = fc;
        while ch != -1 {
            let cu = ch as usize;
            ch_buf[cnt] = cu;
            let mut b = ft.basis[cu];
            if b < 0 {
                b = if is_row { ft.meas_w[cu] } else { ft.meas_h[cu] };
            }
            base_buf[cnt] = b;
            cnt += 1;
            ch = ft.next_sib[cu];
        }

        let mut line_start = 0usize;
        let mut cross_cursor = pad;
        while line_start < cnt {
            let mut line_end = line_start + 1;
            let mut used_main = base_buf[line_start];
            if do_wrap {
                while line_end < cnt {
                    let cand = used_main + g + base_buf[line_end];
                    if cand > avail_main { break; }
                    used_main = cand;
                    line_end += 1;
                }
            } else {
                while line_end < cnt {
                    used_main += g + base_buf[line_end];
                    line_end += 1;
                }
            }
            let free_space = avail_main - used_main;
            let (mut sum_grow, mut sum_shrink_w) = (0i64, 0i64);
            for k in line_start..line_end {
                let cid = ch_buf[k];
                sum_grow += ft.grow[cid];
                sum_shrink_w += ft.shrink[cid] * base_buf[k];
            }
            let (mut main_cursor, mut line_cross) = (pad, 0i64);
            for k in line_start..line_end {
                let cid = ch_buf[k];
                let mut sz = base_buf[k];
                if free_space > 0 && sum_grow > 0 && ft.grow[cid] > 0 {
                    sz += (free_space * ft.grow[cid]) / sum_grow;
                } else if free_space < 0 && sum_shrink_w > 0 && ft.shrink[cid] > 0 {
                    sz += (free_space * ft.shrink[cid] * base_buf[k]) / sum_shrink_w;
                    if sz < 0 { sz = 0; }
                }
                let (cw, ch_h) = if is_row {
                    let w = clamp_v(sz, ft.min_w[cid], ft.max_w[cid]);
                    let raw_h = if !do_wrap && ft.pref_h[cid] == 0 { avail_cross } else { ft.meas_h[cid] };
                    let h = clamp_v(raw_h, ft.min_h[cid], ft.max_h[cid]);
                    ft.out_x[cid] = ft.out_x[u] + main_cursor;
                    ft.out_y[cid] = ft.out_y[u] + cross_cursor;
                    main_cursor += w + g;
                    if h > line_cross { line_cross = h; }
                    (w, h)
                } else {
                    let h = clamp_v(sz, ft.min_h[cid], ft.max_h[cid]);
                    let raw_w = if !do_wrap && ft.pref_w[cid] == 0 { avail_cross } else { ft.meas_w[cid] };
                    let w = clamp_v(raw_w, ft.min_w[cid], ft.max_w[cid]);
                    ft.out_x[cid] = ft.out_x[u] + cross_cursor;
                    ft.out_y[cid] = ft.out_y[u] + main_cursor;
                    main_cursor += h + g;
                    if w > line_cross { line_cross = w; }
                    (w, h)
                };
                ft.out_w[cid] = cw;
                ft.out_h[cid] = ch_h;
            }
            cross_cursor += line_cross + g;
            line_start = line_end;
        }
    }
}

fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n = 1024usize;
    let frames = 480usize;
    let mut ft = FlexTree::new(n);
    let mut rng: i64 = 55119933;

    let mut last_ch = vec![-1i32; n];
    for i in 1..n {
        let p = (i - 1) / 5;
        if ft.first_ch[p] == -1 {
            ft.first_ch[p] = i as i32;
        } else {
            ft.next_sib[last_ch[p] as usize] = i as i32;
        }
        last_ch[p] = i as i32;
    }
    for i in 0..n {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        ft.dir[i] = rng & 1;
        if (i % 7) == 0 { ft.wrap[i] = 1; }
        ft.grow[i] = ((rng >> 2) & 3) * 128;
        ft.shrink[i] = 128 + ((rng >> 4) & 3) * 64;
        if (rng & 7) == 0 { ft.basis[i] = (20 + ((rng >> 8) % 80)) * 256; }
        ft.pad[i] = (2 + (i as i64 & 3) * 2) * 256;
        ft.gap[i] = (2 + ((i as i64 >> 2) & 3)) * 256;
        ft.min_w[i] = 8 * 256; ft.min_h[i] = 8 * 256;
        ft.max_w[i] = 2000 * 256; ft.max_h[i] = 2000 * 256;
        if ft.first_ch[i] == -1 {
            ft.pref_w[i] = (24 + ((rng >> 6) % 96)) * 256;
            ft.pref_h[i] = (16 + ((rng >> 10) % 48)) * 256;
        }
    }

    let mut pre_order = Vec::with_capacity(n);
    pre_order.push(0usize);
    let mut qi = 0;
    while qi < pre_order.len() {
        let u = pre_order[qi];
        qi += 1;
        let mut ch = ft.first_ch[u];
        while ch != -1 {
            pre_order.push(ch as usize);
            ch = ft.next_sib[ch as usize];
        }
    }
    let post_order: Vec<usize> = pre_order.iter().copied().rev().collect();

    let mut ch_buf = [0usize; 32];
    let mut base_buf = [0i64; 32];
    let (mut total_laid_out, mut ck) = (0i64, 0i64);
    for fr in 0..frames {
        ft.out_x[0] = 0; ft.out_y[0] = 0;
        ft.out_w[0] = (800 + (fr as i64 % 60) * 12) * 256;
        ft.out_h[0] = (600 + (fr as i64 % 40) * 8) * 256;
        for k in 0..32 {
            let lid = 256 + ((fr * 29 + k * 23) % (n - 256));
            if ft.first_ch[lid] == -1 {
                ft.pref_w[lid] = (20 + ((fr as i64 + k as i64 * 7) % 100)) * 256;
            }
        }
        measure_pass(&mut ft, &post_order);
        layout_pass(&mut ft, &pre_order, &mut ch_buf, &mut base_buf);
        total_laid_out += n as i64;
        let mut h = 0i64;
        for i in 0..n {
            h = (h * 33 + (ft.out_x[i] >> 8) + (ft.out_y[i] >> 8) * 3 + (ft.out_w[i] >> 8) * 7 + (ft.out_h[i] >> 8) * 11) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }
    println!("{total_laid_out}\n{ck}");
}
