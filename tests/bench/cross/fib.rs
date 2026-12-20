fn fib(n: i64) -> i64 {
    if n == 0 {
        return 0;
    }
    if n == 1 {
        return 1;
    }
    fib(n - 1) + fib(n - 2)
}

fn main() {
    let mut n: i64 = 34;
    if std::env::args().len() > 1000 {
        n -= 1;
    }
    println!("{}", fib(n));
}
