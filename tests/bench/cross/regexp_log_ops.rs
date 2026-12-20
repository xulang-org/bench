use regex::Regex;

fn build_text(rows: i64) -> String {
    let mut out = String::with_capacity((rows as usize) * 68);
    let mut i: i64 = 0;
    while i < rows {
        let id = i + 100;
        let maj = (i % 9) + 1;
        let mn = (i * 7 + 3) % 99;
        out.push_str(&format!(
            "node_id={}, region=us_east_{}; ver={}.{} | tags=alpha,beta,gamma\n",
            id, maj, maj, mn
        ));
        i += 1;
    }
    out
}

fn main() {
    let re_kv = Regex::new(r"[a-zA-Z_][a-zA-Z0-9_]*=[0-9]+").unwrap();
    let re_sep = Regex::new("[,;| \n]+").unwrap();
    let re_ver = Regex::new(r"([0-9]+)\.([0-9]+)").unwrap();

    let text = build_text(36);
    let mut count: i64 = 0;
    let mut checksum: i64 = 0;
    let mut i: i64 = 0;
    while i < 1200 {
        let matches: Vec<&str> = re_kv.find_iter(&text).map(|m| m.as_str()).collect();
        count += matches.len() as i64;
        checksum += matches.len() as i64;
        if let (Some(first), Some(last)) = (matches.first(), matches.last()) {
            checksum += (first.len() + last.len()) as i64;
        }

        let parts: Vec<&str> = re_sep.split(&text).collect();
        count += parts.len() as i64;
        checksum += parts.len() as i64;
        if let Some(first) = parts.first() {
            checksum += first.len() as i64;
        }

        let r1 = re_ver.replace_all(&text, "v$1:$2");
        let r2 = re_kv.replace_all(r1.as_ref(), "KEY=0");
        checksum += (r1.len() + r2.len()) as i64;
        let bytes = r2.as_bytes();
        if !bytes.is_empty() {
            checksum += bytes[0] as i64 + bytes[bytes.len() - 1] as i64;
        }
        i += 1;
    }
    println!("{}", count);
    println!("{}", checksum);
}
