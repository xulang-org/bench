use regex::Regex;

fn push_pad2(out: &mut String, n: i64) {
    if n < 10 {
        out.push('0');
    }
    out.push_str(&n.to_string());
}

fn push_pad4(out: &mut String, n: i64) {
    if n < 10 {
        out.push_str("000");
    } else if n < 100 {
        out.push_str("00");
    } else if n < 1000 {
        out.push('0');
    }
    out.push_str(&n.to_string());
}

fn build_text_b(rows: i64) -> String {
    let methods = ["GET", "POST", "PUT", "DELETE"];
    let mut out = String::with_capacity((rows as usize) * 80);
    let mut i: i64 = 0;
    while i < rows {
        out.push_str("2026-12-01T12:00:");
        push_pad2(&mut out, i % 60);
        let r9 = i % 9;
        if (i % 90) == 15 {
            out.push_str(&format!(
                "Z WARN worker={} msg=ERROR_TIMEOUT elapsed=5000ms status=504\n",
                i
            ));
        } else if (i % 18) == 3 {
            out.push_str(&format!(
                "Z ERR worker={} code=ERROR_CONN:{} host=srv{}\n",
                i,
                1000 + i,
                i % 7
            ));
        } else if r9 == 1 || r9 == 2 || r9 == 4 || r9 == 7 {
            out.push_str(&format!(
                "Z INFO method={} path=/api/v1/items/{} ok latency=12ms\n",
                methods[(i % 4) as usize],
                i
            ));
        } else {
            out.push_str(&format!(
                "Z DBG heartbeat tick={} pool=default queue_depth={}\n",
                i,
                i % 16
            ));
        }
        i += 1;
    }
    out
}

fn build_text_c() -> String {
    let mut out = String::with_capacity(24000);
    let mut i: i64 = 0;
    while i < 200 {
        out.push_str("TS=2026-12-");
        push_pad2(&mut out, (i % 28) + 1);
        out.push(' ');
        push_pad2(&mut out, i % 24);
        out.push(':');
        push_pad2(&mut out, (i * 3) % 60);
        out.push(':');
        push_pad2(&mut out, (i * 7) % 60);
        out.push_str(&format!(" TOK=abcdefgh{} ID={}\n", 1000 + i, i % 97));
        i += 1;
    }
    i = 0;
    while i < 400 {
        out.push_str("PAD_ROW_");
        push_pad4(&mut out, i);
        out.push_str(&format!(
            " CPU={}% MEM={}MB OK\n",
            i % 100,
            128 + (i % 512)
        ));
        i += 1;
    }
    out
}

fn build_text_d() -> String {
    let chunk = "log: foo_ERROR item=12 bar_error MIX_Error; 中文测试正则表达式 性能基准与正确性验证;\n";
    let mut out = String::with_capacity(chunk.len() * 65);
    let mut i: i64 = 0;
    while i < 65 {
        out.push_str(chunk);
        i += 1;
    }
    out
}

fn main() {
    let re_lit = Regex::new(r"ERROR_TIMEOUT").unwrap();
    let re_pfx = Regex::new(r"ERROR_[A-Z]+:[0-9]+").unwrap();
    let re_alt = Regex::new(r"GET|POST|PUT|DELETE").unwrap();
    let re_ts = Regex::new(r"([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2})").unwrap();
    let re_amb = Regex::new(r"([a-z]+)([a-z]+[0-9]+)").unwrap();
    let re_han = Regex::new(r"\p{Han}+").unwrap();
    let re_icase = Regex::new(r"(?i)[a-z]+_error").unwrap();

    let text_b = build_text_b(1800);
    let text_c = build_text_c();
    let text_d = build_text_d();

    let mut match_count: i64 = 0;
    let mut byte_sum: i64 = 0;

    let mut i: i64 = 0;
    while i < 150 {
        for m in re_lit.find_iter(&text_b) {
            match_count += 1;
            byte_sum += (m.end() - m.start()) as i64;
        }
        i += 1;
    }

    i = 0;
    while i < 150 {
        for m in re_pfx.find_iter(&text_b) {
            match_count += 1;
            byte_sum += (m.end() - m.start()) as i64;
        }
        i += 1;
    }

    i = 0;
    while i < 80 {
        for m in re_alt.find_iter(&text_b) {
            match_count += 1;
            byte_sum += (m.end() - m.start()) as i64;
        }
        i += 1;
    }

    i = 0;
    while i < 80 {
        let mut locs = re_ts.capture_locations();
        let mut pos = 0usize;
        while let Some(m) = re_ts.captures_read_at(&mut locs, &text_c, pos) {
            match_count += 1;
            let mut k = 0usize;
            while k < locs.len() {
                if let Some((s, e)) = locs.get(k) {
                    byte_sum += (e - s) as i64;
                }
                k += 1;
            }
            pos = if m.end() > m.start() { m.end() } else { m.start() + 1 };
            if pos > text_c.len() {
                break;
            }
        }
        i += 1;
    }

    i = 0;
    while i < 80 {
        let mut locs = re_amb.capture_locations();
        let mut pos = 0usize;
        while let Some(m) = re_amb.captures_read_at(&mut locs, &text_c, pos) {
            match_count += 1;
            let mut k = 0usize;
            while k < locs.len() {
                if let Some((s, e)) = locs.get(k) {
                    byte_sum += (e - s) as i64;
                }
                k += 1;
            }
            pos = if m.end() > m.start() { m.end() } else { m.start() + 1 };
            if pos > text_c.len() {
                break;
            }
        }
        i += 1;
    }

    i = 0;
    while i < 80 {
        for m in re_han.find_iter(&text_d) {
            match_count += 1;
            byte_sum += (m.end() - m.start()) as i64;
        }
        i += 1;
    }

    i = 0;
    while i < 80 {
        for m in re_icase.find_iter(&text_d) {
            match_count += 1;
            byte_sum += (m.end() - m.start()) as i64;
        }
        i += 1;
    }

    println!("{}", match_count);
    println!("{}", byte_sum);
}
