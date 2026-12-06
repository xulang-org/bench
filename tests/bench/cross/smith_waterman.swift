struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let nPairs = 120
        let seqLen = 256
        let matchS: Int64 = 3
        let mismatchS: Int64 = -2
        let gapOpen: Int64 = -5
        let gapExt: Int64 = -1

        var seqA = [Int64](repeating: 0, count: seqLen)
        var seqB = [Int64](repeating: 0, count: seqLen)
        var hPrev = [Int64](repeating: 0, count: seqLen + 1)
        var hCurr = [Int64](repeating: 0, count: seqLen + 1)
        var eRow = [Int64](repeating: -1000000, count: seqLen + 1)

        var rng: Int64 = 192837465
        var totalBest: Int64 = 0
        var ck: Int64 = 0

        for _ in 0..<nPairs {
            for i in 0..<seqLen {
                rng = (rng * 1103515245 + 12345) & 2147483647
                let b = (rng >> 8) & 3
                seqA[i] = b
                rng = (rng * 1103515245 + 12345) & 2147483647
                if (rng % 5) == 0 {
                    seqB[i] = (b + 1 + ((rng >> 4) % 3)) & 3
                } else {
                    seqB[i] = b
                }
            }
            for i in 0...seqLen {
                hPrev[i] = 0
                eRow[i] = -1000000
            }
            var bestScore: Int64 = 0
            var bestEndI: Int64 = 0
            var bestEndJ: Int64 = 0
            for r in 1...seqLen {
                let ai = seqA[r - 1]
                hCurr[0] = 0
                var f: Int64 = -1000000
                for c in 1...seqLen {
                    let sub = (ai == seqB[c - 1]) ? matchS : mismatchS
                    let e1 = hPrev[c] + gapOpen
                    let e2 = eRow[c] + gapExt
                    let ev = (e2 > e1) ? e2 : e1
                    eRow[c] = ev
                    let f1 = hCurr[c - 1] + gapOpen
                    let f2 = f + gapExt
                    f = (f2 > f1) ? f2 : f1
                    var hv = hPrev[c - 1] + sub
                    if ev > hv { hv = ev }
                    if f > hv { hv = f }
                    if hv < 0 { hv = 0 }
                    hCurr[c] = hv
                    if hv > bestScore {
                        bestScore = hv
                        bestEndI = Int64(r)
                        bestEndJ = Int64(c)
                    }
                }
                for c in 0...seqLen { hPrev[c] = hCurr[c] }
            }
            totalBest += bestScore
            ck = (ck * 31 + bestScore * 17 + bestEndI * 7 + bestEndJ) % modV
        }
        print(totalBest)
        print(ck)
    }
}
Main.main()
