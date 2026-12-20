fn main() {
    let mut limit: i64 = 50_000_000;
    let argc = std::env::args().len() as i64;
    if argc > 1000 {
        limit -= argc;
    }
    let mut s: i64 = 0;
    let mut i: i64 = 0;
    while i < limit {
        s += i & 1023;
        i += 1;
    }
    println!("{}", s);
}
