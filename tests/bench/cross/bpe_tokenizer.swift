func run() {
    let modV: Int64 = 1000000007
    let nRules = 64
    let vocab = 256 + nRules

    var leftTok = [Int64](repeating: 0, count: nRules)
    var rightTok = [Int64](repeating: 0, count: nRules)
    let seedsL: [Int64] = [116, 101, 105, 97, 111, 114, 101, 115, 116, 97, 105, 111, 100, 110, 108, 99, 112, 109, 102, 103, 117, 118, 119, 121, 32, 44, 46, 58, 48, 49, 50, 61]
    let seedsR: [Int64] = [104, 32, 110, 110, 110, 101, 114, 32, 105, 116, 115, 114, 32, 100, 101, 111, 114, 97, 111, 101, 115, 101, 104, 32, 116, 32, 32, 32, 48, 48, 48, 32]

    var pairRank = [Int64](repeating: -1, count: vocab * vocab)
    var rng: Int64 = 13572468
    for i in 0..<nRules {
        var l: Int64
        var r: Int64
        if i < 32 {
            l = seedsL[i]
            r = seedsR[i]
        } else {
            let ii = Int64(i)
            rng = (rng * 1103515245 + 12345) & 2147483647
            l = 256 + (rng % ii)
            rng = (rng * 1103515245 + 12345) & 2147483647
            if (rng & 1) == 0 {
                r = 97 + ((rng >> 4) % 26)
            } else {
                r = 256 + ((rng >> 4) % ii)
            }
        }
        while pairRank[Int(l) * vocab + Int(r)] != -1 {
            r = (r + 1) % Int64(256 + i)
            if r < 32 { r = 32 }
        }
        leftTok[i] = l
        rightTok[i] = r
        pairRank[Int(l) * vocab + Int(r)] = Int64(i)
    }

    let nBytes = 2048
    let words = Array("the internet and one resting for compiler data : 001020, state. ".utf8)
    var corpus = [Int64](repeating: 0, count: nBytes)
    for i in 0..<nBytes {
        rng = (rng * 1103515245 + 12345) & 2147483647
        if (rng % 5) != 0 {
            corpus[i] = Int64(words[i & 63])
        } else {
            corpus[i] = 97 + ((rng >> 8) % 26)
        }
    }

    var buf = [Int64](repeating: 0, count: nBytes)
    var nextBuf = [Int64](repeating: 0, count: nBytes)
    var dec = [Int64](repeating: 0, count: nBytes)
    var stk = [Int64](repeating: 0, count: nBytes)

    var totalTokens: Int64 = 0
    var ck: Int64 = 0
    for rep in 0..<120 {
        for i in 0..<nBytes {
            var b = corpus[(i + rep * 17) & (nBytes - 1)]
            if (i & 31) == 0 { b = 97 + ((b + Int64(rep)) % 26) }
            buf[i] = b
        }
        var blen = nBytes
        while blen >= 2 {
            var bestRank: Int64 = 999999
            var bestL: Int64 = -1
            var bestR: Int64 = -1
            for i in 0..<(blen - 1) {
                let rk = pairRank[Int(buf[i]) * vocab + Int(buf[i + 1])]
                if rk >= 0 && rk < bestRank {
                    bestRank = rk
                    bestL = buf[i]
                    bestR = buf[i + 1]
                }
            }
            if bestRank == 999999 { break }
            let merged = 256 + bestRank
            var nlen = 0
            var i = 0
            while i < blen {
                if i + 1 < blen && buf[i] == bestL && buf[i + 1] == bestR {
                    nextBuf[nlen] = merged
                    nlen += 1
                    i += 2
                } else {
                    nextBuf[nlen] = buf[i]
                    nlen += 1
                    i += 1
                }
            }
            for j in 0..<nlen { buf[j] = nextBuf[j] }
            blen = nlen
        }

        totalTokens += Int64(blen)
        var dlen = 0
        for i in 0..<blen {
            var sp = 1
            stk[0] = buf[i]
            while sp > 0 {
                sp -= 1
                let t = stk[sp]
                if t < 256 {
                    dec[dlen] = t
                    dlen += 1
                } else {
                    let ri = Int(t - 256)
                    stk[sp] = rightTok[ri]
                    stk[sp + 1] = leftTok[ri]
                    sp += 2
                }
            }
        }
        if dlen != nBytes { return }
        for i in 0..<nBytes {
            var orig = corpus[(i + rep * 17) & (nBytes - 1)]
            if (i & 31) == 0 { orig = 97 + ((orig + Int64(rep)) % 26) }
            if dec[i] != orig { return }
        }
        var h = Int64(blen)
        for i in 0..<blen { h = (h * 131 + buf[i]) % modV }
        ck = (ck * 31 + h) % modV
    }
    print("\(totalTokens)\n\(ck)")
}

run()
