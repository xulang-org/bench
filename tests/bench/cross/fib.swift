func fib(_ n: Int64) -> Int64 {
    if n == 0 {
        return 0
    }
    if n == 1 {
        return 1
    }
    return fib(n - 1) + fib(n - 2)
}

var n: Int64 = 34
if CommandLine.arguments.count > 1000 {
    n -= 1
}
print(fib(n))
