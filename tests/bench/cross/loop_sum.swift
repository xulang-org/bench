var limit: Int64 = 50_000_000
let argc = Int64(CommandLine.arguments.count)
if argc > 1000 {
    limit -= argc
}
var s: Int64 = 0
var i: Int64 = 0
while i < limit {
    s += i & 1023
    i += 1
}
print(s)
