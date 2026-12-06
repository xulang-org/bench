struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let k = 10, n = 14, shardSz = 2048, nStripes = 64

        var gfExp = [Int](repeating: 0, count: 512)
        var gfLog = [Int](repeating: 0, count: 256)
        var x = 1
        for i in 0..<255 {
            gfExp[i] = x; gfExp[i + 255] = x; gfLog[x] = i
            x <<= 1
            if x >= 256 { x ^= 285 }
        }
        func gfMul(_ a: Int, _ b: Int) -> Int {
            (a == 0 || b == 0) ? 0 : gfExp[gfLog[a] + gfLog[b]]
        }

        var encMat = [Int](repeating: 0, count: n * k)
        for r in 0..<k { encMat[r * k + r] = 1 }
        for r in 0..<4 {
            for c in 0..<k { encMat[(k + r) * k + c] = gfExp[255 - gfLog[r ^ (4 + c)]] }
        }

        var data = [Int](repeating: 0, count: k * shardSz)
        var shards = [Int](repeating: 0, count: n * shardSz)
        var rec = [Int](repeating: 0, count: k * shardSz)
        var subMat = [Int](repeating: 0, count: k * k)
        var invMat = [Int](repeating: 0, count: k * k)
        var surv = [Int](repeating: 0, count: k)

        var rng: Int64 = 246813579
        var reconstructedBytes: Int64 = 0, ck: Int64 = 0

        for stripe in 0..<nStripes {
            for i in 0..<(k * shardSz) {
                rng = (rng * 1103515245 + 12345) & 2147483647
                let v = Int((rng >> 8) & 255)
                data[i] = v; shards[i] = v
            }
            for p in 0..<4 {
                let dstOff = (k + p) * shardSz
                for i in 0..<shardSz { shards[dstOff + i] = 0 }
                for c in 0..<k {
                    let coef = encMat[(k + p) * k + c]
                    if coef != 0 {
                        let lc = gfLog[coef], srcOff = c * shardSz
                        for i in 0..<shardSz {
                            let d = data[srcOff + i]
                            if d != 0 { shards[dstOff + i] ^= gfExp[lc + gfLog[d]] }
                        }
                    }
                }
            }
            let dropStart = (stripe * 3) % n
            var isDrop = [Int](repeating: 0, count: n)
            for d in 0..<4 { isDrop[(dropStart + d) % n] = 1 }
            var si = 0
            for i in 0..<n where isDrop[i] == 0 { surv[si] = i; si += 1 }

            for r in 0..<k {
                let sr = surv[r]
                for c in 0..<k {
                    subMat[r * k + c] = encMat[sr * k + c]
                    invMat[r * k + c] = (r == c) ? 1 : 0
                }
            }
            for col in 0..<k {
                var piv = col
                while piv < k && subMat[piv * k + col] == 0 { piv += 1 }
                if piv != col {
                    for c in 0..<k {
                        subMat.swapAt(col * k + c, piv * k + c)
                        invMat.swapAt(col * k + c, piv * k + c)
                    }
                }
                let invP = gfExp[255 - gfLog[subMat[col * k + col]]]
                for c in 0..<k {
                    subMat[col * k + c] = gfMul(subMat[col * k + c], invP)
                    invMat[col * k + c] = gfMul(invMat[col * k + c], invP)
                }
                for r in 0..<k where r != col && subMat[r * k + col] != 0 {
                    let fac = subMat[r * k + col]
                    for c in 0..<k {
                        subMat[r * k + c] ^= gfMul(fac, subMat[col * k + c])
                        invMat[r * k + c] ^= gfMul(fac, invMat[col * k + c])
                    }
                }
            }
            for r in 0..<k {
                let dstOff = r * shardSz
                for i in 0..<shardSz { rec[dstOff + i] = 0 }
                for c in 0..<k {
                    let coef = invMat[r * k + c]
                    if coef != 0 {
                        let lc = gfLog[coef], srcOff = surv[c] * shardSz
                        for i in 0..<shardSz {
                            let sv = shards[srcOff + i]
                            if sv != 0 { rec[dstOff + i] ^= gfExp[lc + gfLog[sv]] }
                        }
                    }
                }
            }
            var h: Int64 = 0
            for i in 0..<(k * shardSz) {
                if rec[i] != data[i] { print(-1); return }
                if (i & 31) == 0 { h = (h * 131 + Int64(rec[i])) % modV }
            }
            reconstructedBytes += Int64(k * shardSz)
            ck = (ck * 31 + h) % modV
        }
        print(reconstructedBytes)
        print(ck)
    }
}
Main.main()
