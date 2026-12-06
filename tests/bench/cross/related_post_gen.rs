fn main() {
    let mod_v: i64 = 1_000_000_007;
    let n_posts = 4000usize;
    let n_tags = 96usize;

    let mut zipf_cdf = vec![0i64; n_tags];
    let mut w_sum = 0i64;
    for t in 0..n_tags {
        w_sum += 100000 / (t as i64 + 4);
        zipf_cdf[t] = w_sum;
    }

    let mut post_tag_off = vec![0usize; n_posts];
    let mut post_tag_cnt = vec![0usize; n_posts];
    let mut post_tags = Vec::with_capacity(n_posts * 6);
    let mut tag_deg = vec![0usize; n_tags];

    let mut rng: i64 = 44882211;
    for p in 0..n_posts {
        let off_p = post_tags.len();
        post_tag_off[p] = off_p;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        let nt = 3 + (rng % 4) as usize;
        let mut added = 0usize;
        while added < nt {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            let rval = rng % w_sum;
            let (mut lo, mut hi) = (0usize, n_tags - 1);
            while lo < hi {
                let mid = (lo + hi) / 2;
                if zipf_cdf[mid] <= rval { lo = mid + 1; } else { hi = mid; }
            }
            if !post_tags[off_p..off_p + added].contains(&lo) {
                post_tags.push(lo);
                tag_deg[lo] += 1;
                added += 1;
            }
        }
        post_tag_cnt[p] = added;
    }

    let mut tag_head = vec![0usize; n_tags + 1];
    let mut acc = 0usize;
    for t in 0..n_tags {
        tag_head[t] = acc;
        acc += tag_deg[t];
    }
    tag_head[n_tags] = acc;

    let mut tag_posts = vec![0usize; acc];
    let mut tag_cur = tag_head[..n_tags].to_vec();
    for p in 0..n_posts {
        let off_p = post_tag_off[p];
        let cnt_p = post_tag_cnt[p];
        for k in 0..cnt_p {
            let tg = post_tags[off_p + k];
            tag_posts[tag_cur[tg]] = p;
            tag_cur[tg] += 1;
        }
    }

    let mut counts = vec![0i64; n_posts];
    let mut seen = vec![-1i32; n_posts];
    let mut touched = vec![0usize; n_posts];
    let (mut total_pairs, mut ck) = (0i64, 0i64);
    let mults = [1i64, 3, 5, 7, 11];

    for p in 0..n_posts {
        let off_p = post_tag_off[p];
        let cnt_p = post_tag_cnt[p];
        let mut n_touched = 0usize;
        for k in 0..cnt_p {
            let tg = post_tags[off_p + k];
            for &q in &tag_posts[tag_head[tg]..tag_head[tg + 1]] {
                if q != p {
                    if seen[q] != p as i32 {
                        seen[q] = p as i32;
                        counts[q] = 1;
                        touched[n_touched] = q;
                        n_touched += 1;
                    } else {
                        counts[q] += 1;
                    }
                }
            }
        }
        let mut top_id = [-1i32; 5];
        let mut top_s = [0i64; 5];
        for &q in &touched[..n_touched] {
            let key = counts[q] * 100000 + (50000 - q as i64);
            if key > top_s[0] {
                top_s.copy_within(0..4, 1);
                top_id.copy_within(0..4, 1);
                top_s[0] = key;
                top_id[0] = q as i32;
            } else if key > top_s[1] {
                top_s.copy_within(1..4, 2);
                top_id.copy_within(1..4, 2);
                top_s[1] = key;
                top_id[1] = q as i32;
            } else if key > top_s[2] {
                top_s.copy_within(2..4, 3);
                top_id.copy_within(2..4, 3);
                top_s[2] = key;
                top_id[2] = q as i32;
            } else if key > top_s[3] {
                top_s[4] = top_s[3];
                top_id[4] = top_id[3];
                top_s[3] = key;
                top_id[3] = q as i32;
            } else if key > top_s[4] {
                top_s[4] = key;
                top_id[4] = q as i32;
            }
        }
        let mut h = 0i64;
        for i in 0..5 {
            if top_id[i] != -1 {
                total_pairs += 1;
                h += (top_id[i] as i64 + 1) * counts[top_id[i] as usize] * mults[i];
            }
        }
        ck = (ck * 31 + h) % mod_v;
    }
    println!("{total_pairs}\n{ck}");
}
