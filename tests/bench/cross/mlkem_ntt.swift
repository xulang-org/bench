struct Main {
    static func bitrev7(_ x: Int) -> Int {
        var r = 0
        for i in 0..<7 { r = (r << 1) | ((x >> i) & 1) }
        return r
    }

    static func modQ(_ a: Int) -> Int {
        let r = a % 3329
        return r < 0 ? r + 3329 : r
    }

    static func main() {
        let modV: Int64 = 1000000007
        let q = 3329, kDim = 3, rounds = 800

        var powZ = [Int](repeating: 0, count: 128)
        var cur = 1
        for i in 0..<128 { powZ[i] = cur; cur = (cur * 17) % q }
        var zetas = [Int](repeating: 0, count: 128)
        for i in 0..<128 { zetas[i] = powZ[bitrev7(i)] }

        var matA = [Int](repeating: 0, count: kDim * kDim * 256)
        var vecS = [Int](repeating: 0, count: kDim * 256)
        var vecE = [Int](repeating: 0, count: kDim * 256)
        var vecT = [Int](repeating: 0, count: kDim * 256)

        var rng: Int64 = 654321987
        for i in 0..<(kDim * kDim * 256) {
            rng = (rng * 1103515245 + 12345) & 2147483647
            matA[i] = Int((rng >> 8) % Int64(q))
        }

        func nttFwd(_ off: Int) {
            var k = 1, len = 128
            while len >= 2 {
                var start = 0
                while start < 256 {
                    let z = zetas[k]; k += 1
                    for j in start..<(start + len) {
                        let t = (z * vecS[off + j + len]) % 3329
                        let u = vecS[off + j]
                        var hi = u + t; if hi >= 3329 { hi -= 3329 }
                        var lo = u - t; if lo < 0 { lo += 3329 }
                        vecS[off + j] = hi; vecS[off + j + len] = lo
                    }
                    start += len * 2
                }
                len >>= 1
            }
        }

        func nttInv(_ off: Int) {
            var k = 127, len = 2
            while len <= 128 {
                var start = 0
                while start < 256 {
                    let z = zetas[k]; k -= 1
                    for j in start..<(start + len) {
                        let t = vecT[off + j]
                        var sum = t + vecT[off + j + len]; if sum >= 3329 { sum -= 3329 }
                        var diff = vecT[off + j + len] - t; if diff < 0 { diff += 3329 }
                        vecT[off + j] = sum; vecT[off + j + len] = (z * diff) % 3329
                    }
                    start += len * 2
                }
                len <<= 1
            }
            for j in 0..<256 { vecT[off + j] = (vecT[off + j] * 3303) % 3329 }
        }

        var coeffSum: Int64 = 0, ck: Int64 = 0
        for rd in 0..<rounds {
            for i in 0..<(kDim * 256) {
                rng = (rng * 1103515245 + 12345) & 2147483647
                vecS[i] = modQ(Int(((rng >> 8) & 3) - ((rng >> 10) & 3)))
                rng = (rng * 1103515245 + 12345) & 2147483647
                vecE[i] = modQ(Int(((rng >> 8) & 3) - ((rng >> 10) & 3)))
                vecT[i] = 0
            }
            for r in 0..<kDim { nttFwd(r * 256) }
            for r in 0..<kDim {
                let roff = r * 256
                for c in 0..<kDim {
                    let aoff = (r * kDim + c) * 256, boff = c * 256
                    for i in 0..<64 {
                        let z = zetas[64 + i], i0 = i * 4
                        let a0 = matA[aoff + i0], a1 = matA[aoff + i0 + 1]
                        let b0 = vecS[boff + i0], b1 = vecS[boff + i0 + 1]
                        let c0 = (a0 * b0 + ((a1 * b1) % 3329) * z) % 3329
                        let c1 = (a0 * b1 + a1 * b0) % 3329
                        vecT[roff + i0] = (vecT[roff + i0] + c0) % 3329
                        vecT[roff + i0 + 1] = (vecT[roff + i0 + 1] + c1) % 3329
                        let i1 = i0 + 2
                        let a2 = matA[aoff + i1], a3 = matA[aoff + i1 + 1]
                        let b2 = vecS[boff + i1], b3 = vecS[boff + i1 + 1]
                        let d0 = (a2 * b2 + ((a3 * b3) % 3329) * (3329 - z)) % 3329
                        let d1 = (a2 * b3 + a3 * b2) % 3329
                        vecT[roff + i1] = (vecT[roff + i1] + d0) % 3329
                        vecT[roff + i1 + 1] = (vecT[roff + i1 + 1] + d1) % 3329
                    }
                }
                nttInv(roff)
                for i in 0..<256 { vecT[roff + i] = (vecT[roff + i] + vecE[roff + i]) % q }
            }
            var h: Int64 = 0
            for i in 0..<(kDim * 256) {
                let v = Int64(vecT[i])
                coeffSum += v
                if (i & 15) == 0 { h = (h * 131 + v) % modV }
            }
            matA[(rd * 17) % (kDim * kDim * 256)] = (vecT[0] + vecT[255]) % q
            ck = (ck * 31 + h) % modV
        }
        print(coeffSum)
        print(ck)
    }
}
Main.main()
