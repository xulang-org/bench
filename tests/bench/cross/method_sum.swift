struct Acc {
    var n: Int64 = 0
    mutating func add(_ x: Int64) {
        n += x
    }
}

var limit: Int64 = 8_000_000
let argc = Int64(CommandLine.arguments.count)
if argc > 1000 {
    limit -= argc
}
var a = Acc()
var i: Int64 = 0
while i < limit {
    a.add(i & 7)
    i += 1
}
print(a.n)
