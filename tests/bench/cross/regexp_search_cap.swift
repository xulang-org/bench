import Foundation

func pad2(_ n: Int64) -> String {
    n < 10 ? "0\(n)" : "\(n)"
}

func pad4(_ n: Int64) -> String {
    if n < 10 { return "000\(n)" }
    if n < 100 { return "00\(n)" }
    if n < 1000 { return "0\(n)" }
    return "\(n)"
}

func buildTextB(_ rows: Int64) -> String {
    let methods = ["GET", "POST", "PUT", "DELETE"]
    var out = ""
    var i: Int64 = 0
    while i < rows {
        out += "2026-12-01T12:00:\(pad2(i % 60))"
        let r9 = i % 9
        if (i % 90) == 15 {
            out += "Z WARN worker=\(i) msg=ERROR_TIMEOUT elapsed=5000ms status=504\n"
        } else if (i % 18) == 3 {
            out += "Z ERR worker=\(i) code=ERROR_CONN:\(1000 + i) host=srv\(i % 7)\n"
        } else if r9 == 1 || r9 == 2 || r9 == 4 || r9 == 7 {
            out += "Z INFO method=\(methods[Int(i % 4)]) path=/api/v1/items/\(i) ok latency=12ms\n"
        } else {
            out += "Z DBG heartbeat tick=\(i) pool=default queue_depth=\(i % 16)\n"
        }
        i += 1
    }
    return out
}

func buildTextC() -> String {
    var out = ""
    var i: Int64 = 0
    while i < 200 {
        out += "TS=2026-12-\(pad2((i % 28) + 1)) \(pad2(i % 24)):\(pad2((i * 3) % 60)):\(pad2((i * 7) % 60)) TOK=abcdefgh\(1000 + i) ID=\(i % 97)\n"
        i += 1
    }
    i = 0
    while i < 400 {
        out += "PAD_ROW_\(pad4(i)) CPU=\(i % 100)% MEM=\(128 + (i % 512))MB OK\n"
        i += 1
    }
    return out
}

func buildTextD() -> String {
    let chunk = "log: foo_ERROR item=12 bar_error MIX_Error; 中文测试正则表达式 性能基准与正确性验证;\n"
    var out = ""
    var i: Int64 = 0
    while i < 65 {
        out += chunk
        i += 1
    }
    return out
}

func runBench() {
    guard #available(macOS 13.0, *) else {
        fatalError("Regex requires macOS 13.0+")
    }
    do {
        let reLit = try Regex("ERROR_TIMEOUT")
        let rePfx = try Regex("ERROR_[A-Z]+:[0-9]+")
        let reAlt = try Regex("GET|POST|PUT|DELETE")
        let reTS = try Regex("([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2})")
        let reAmb = try Regex("([a-z]+)([a-z]+[0-9]+)")
        let reHan = try Regex("\\p{Han}+")
        let reIcase = try Regex("(?i)[a-z]+_error")

        let textB = buildTextB(1800)
        let textC = buildTextC()
        let textD = buildTextD()

        var matchCount: Int64 = 0
        var byteSum: Int64 = 0

        var i: Int64 = 0
        while i < 150 {
            let matches = textB.matches(of: reLit)
            matchCount += Int64(matches.count)
            for m in matches {
                byteSum += Int64(textB[m.range].utf8.count)
            }
            i += 1
        }

        i = 0
        while i < 150 {
            let matches = textB.matches(of: rePfx)
            matchCount += Int64(matches.count)
            for m in matches {
                byteSum += Int64(textB[m.range].utf8.count)
            }
            i += 1
        }

        i = 0
        while i < 80 {
            let matches = textB.matches(of: reAlt)
            matchCount += Int64(matches.count)
            for m in matches {
                byteSum += Int64(textB[m.range].utf8.count)
            }
            i += 1
        }

        i = 0
        while i < 80 {
            let matches = textC.matches(of: reTS)
            matchCount += Int64(matches.count)
            for m in matches {
                for comp in m.output {
                    if let rng = comp.range {
                        byteSum += Int64(textC[rng].utf8.count)
                    }
                }
            }
            i += 1
        }

        i = 0
        while i < 80 {
            let matches = textC.matches(of: reAmb)
            matchCount += Int64(matches.count)
            for m in matches {
                for comp in m.output {
                    if let rng = comp.range {
                        byteSum += Int64(textC[rng].utf8.count)
                    }
                }
            }
            i += 1
        }

        i = 0
        while i < 80 {
            let matches = textD.matches(of: reHan)
            matchCount += Int64(matches.count)
            for m in matches {
                byteSum += Int64(textD[m.range].utf8.count)
            }
            i += 1
        }

        i = 0
        while i < 80 {
            let matches = textD.matches(of: reIcase)
            matchCount += Int64(matches.count)
            for m in matches {
                byteSum += Int64(textD[m.range].utf8.count)
            }
            i += 1
        }

        print(matchCount)
        print(byteSum)
    } catch {
        fatalError("regex error: \(error)")
    }
}

runBench()
