struct Main {
    static let kDr = [-2, -2, -1, -1, 1, 1, 2, 2]
    static let kDf = [-1, 1, -2, 2, -2, 2, -1, 1]
    static let sDr = [-1, 1, 0, 0, -1, -1, 1, 1]
    static let sDf = [0, 0, -1, 1, -1, 1, -1, 1]
    static let pval = [0, 100, 320, 330, 500, 900, 20000]

    static func main() {
        let modV: Int64 = 1000000007
        var board = [Int](repeating: 0, count: 64)
        var zob = [Int64](); zob.reserveCapacity(13 * 64)
        var rng: Int64 = 88776655
        for _ in 0..<(13 * 64) {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let hi = rng
            rng = (rng * 1103515245 + 12345) & 2147483647
            let lo = rng
            zob.append(((hi & 1073741823) << 31) | lo)
        }
        var ttKey = [Int64](repeating: 0, count: 16384)
        var ttVal = [Int](repeating: 0, count: 16384)
        var ttDepth = [Int](repeating: -1, count: 16384)
        var ttFlag = [Int](repeating: 0, count: 16384)
        var ttMove = [Int](repeating: 0, count: 16384)
        var mvBuf = [Int](repeating: 0, count: 16 * 128)
        var nodes: Int64 = 0
        var hash: Int64 = 0

        func evalBoard(_ stm: Int) -> Int {
            var sc = 0
            for sq in 0..<64 {
                let p = board[sq]
                if p != 0 {
                    let r = sq >> 3, f = sq & 7
                    let cr = r > 3 ? 7 - r : r, cf = f > 3 ? 7 - f : f
                    let center = (cr + cf) * 4
                    if p > 0 {
                        sc += pval[p] + center
                        if p == 1 { sc += (7 - r) * 5 }
                    } else {
                        let ap = -p
                        sc -= pval[ap] + center
                        if ap == 1 { sc -= r * 5 }
                    }
                }
            }
            return sc * stm
        }

        func genMoves(_ ply: Int, _ stm: Int, _ capsOnly: Bool, _ ttMv: Int) -> Int {
            let base = ply * 128
            var cnt = 0
            for sq in 0..<64 {
                let p = board[sq]
                if (stm == 1 && p > 0) || (stm == -1 && p < 0) {
                    let ap = p * stm, r = sq >> 3, f = sq & 7
                    if ap == 1 {
                        let dr = stm == 1 ? -1 : 1, nr = r + dr
                        if nr >= 0 && nr < 8 {
                            if !capsOnly {
                                let tsq = nr * 8 + f
                                if board[tsq] == 0 {
                                    var sc = (nr == 0 || nr == 7) ? 800 : 10
                                    let mv = (sq << 6) | tsq
                                    if mv == ttMv { sc += 10000 }
                                    mvBuf[base + cnt] = (sc << 16) | mv; cnt += 1
                                    if (stm == 1 && r == 6) || (stm == -1 && r == 1) {
                                        let tsq2 = (r + dr * 2) * 8 + f
                                        if board[tsq2] == 0 {
                                            let mv2 = (sq << 6) | tsq2
                                            let sc2 = 15 + (mv2 == ttMv ? 10000 : 0)
                                            mvBuf[base + cnt] = (sc2 << 16) | mv2; cnt += 1
                                        }
                                    }
                                }
                            }
                            var df = -1
                            while df <= 1 {
                                let nf = f + df
                                if nf >= 0 && nf < 8 {
                                    let tsq = nr * 8 + nf, tp = board[tsq]
                                    if tp * stm < 0 {
                                        let mv = (sq << 6) | tsq
                                        let sc = 1000 + pval[-tp * stm] - 10 + (mv == ttMv ? 10000 : 0)
                                        mvBuf[base + cnt] = (sc << 16) | mv; cnt += 1
                                    }
                                }
                                df += 2
                            }
                        }
                    } else if ap == 2 {
                        for k in 0..<8 {
                            let nr = r + kDr[k], nf = f + kDf[k]
                            if nr >= 0 && nr < 8 && nf >= 0 && nf < 8 {
                                let tsq = nr * 8 + nf, tp = board[tsq], mv = (sq << 6) | tsq
                                if tp == 0 && !capsOnly {
                                    mvBuf[base + cnt] = ((25 + (mv == ttMv ? 10000 : 0)) << 16) | mv; cnt += 1
                                } else if tp * stm < 0 {
                                    mvBuf[base + cnt] = ((1000 + pval[-tp * stm] - 32 + (mv == ttMv ? 10000 : 0)) << 16) | mv; cnt += 1
                                }
                            }
                        }
                    } else if ap == 6 {
                        for dr in -1...1 {
                            for df in -1...1 where dr != 0 || df != 0 {
                                let nr = r + dr, nf = f + df
                                if nr >= 0 && nr < 8 && nf >= 0 && nf < 8 {
                                    let tsq = nr * 8 + nf, tp = board[tsq], mv = (sq << 6) | tsq
                                    if tp == 0 && !capsOnly {
                                        mvBuf[base + cnt] = ((5 + (mv == ttMv ? 10000 : 0)) << 16) | mv; cnt += 1
                                    } else if tp * stm < 0 {
                                        mvBuf[base + cnt] = ((1000 + pval[-tp * stm] - 200 + (mv == ttMv ? 10000 : 0)) << 16) | mv; cnt += 1
                                    }
                                }
                            }
                        }
                    } else {
                        let dBeg = ap == 3 ? 4 : 0, dEnd = ap == 4 ? 4 : 8
                        for d in dBeg..<dEnd {
                            let dr = sDr[d], df = sDf[d]
                            var nr = r + dr, nf = f + df
                            while nr >= 0 && nr < 8 && nf >= 0 && nf < 8 {
                                let tsq = nr * 8 + nf, tp = board[tsq], mv = (sq << 6) | tsq
                                if tp == 0 {
                                    if !capsOnly {
                                        mvBuf[base + cnt] = ((20 + (mv == ttMv ? 10000 : 0)) << 16) | mv; cnt += 1
                                    }
                                    nr += dr; nf += df
                                } else {
                                    if tp * stm < 0 {
                                        mvBuf[base + cnt] = ((1000 + pval[-tp * stm] - ap * 10 + (mv == ttMv ? 10000 : 0)) << 16) | mv; cnt += 1
                                    }
                                    break
                                }
                            }
                        }
                    }
                }
            }
            return cnt
        }

        func qsearch(_ ply: Int, _ alphaIn: Int, _ beta: Int, _ stm: Int) -> Int {
            nodes += 1
            let standPat = evalBoard(stm)
            if standPat >= beta { return beta }
            var alpha = alphaIn
            if standPat > alpha { alpha = standPat }
            if ply >= 12 { return alpha }
            let cnt = genMoves(ply, stm, true, 0), base = ply * 128
            for i in 0..<cnt {
                var bestJ = i, bestS = mvBuf[base + i]
                for j in (i + 1)..<cnt where mvBuf[base + j] > bestS { bestS = mvBuf[base + j]; bestJ = j }
                mvBuf.swapAt(base + bestJ, base + i)
                let mv = bestS & 4095, fromSq = mv >> 6, toSq = mv & 63
                let mover = board[fromSq], cap = board[toSq]
                if cap == 6 || cap == -6 { return 19000 - ply }
                let oldH = hash
                let newP = ((mover == 1 && (toSq >> 3) == 0) || (mover == -1 && (toSq >> 3) == 7)) ? 5 * stm : mover
                board[fromSq] = 0; board[toSq] = newP
                hash = oldH ^ zob[(mover + 6) * 64 + fromSq] ^ zob[(cap + 6) * 64 + toSq] ^ zob[(newP + 6) * 64 + toSq]
                let score = -qsearch(ply + 1, -beta, -alpha, -stm)
                board[fromSq] = mover; board[toSq] = cap; hash = oldH
                if score >= beta { return beta }
                if score > alpha { alpha = score }
            }
            return alpha
        }

        func alphabeta(_ ply: Int, _ depth: Int, _ alphaIn: Int, _ betaIn: Int, _ stm: Int) -> Int {
            if depth <= 0 { return qsearch(ply, alphaIn, betaIn, stm) }
            nodes += 1
            var alpha = alphaIn, beta = betaIn
            let origAlpha = alpha
            let key = hash ^ Int64(stm + 2), idx = Int(key & 16383)
            var ttMv = 0
            if ttFlag[idx] != 0 && ttKey[idx] == key {
                ttMv = ttMove[idx]
                if ttDepth[idx] >= depth {
                    let tv = ttVal[idx], tf = ttFlag[idx]
                    if tf == 1 { return tv }
                    if tf == 2 && tv > alpha { alpha = tv }
                    if tf == 3 && tv < beta { beta = tv }
                    if alpha >= beta { return tv }
                }
            }
            let cnt = genMoves(ply, stm, false, ttMv)
            if cnt == 0 { return 0 }
            let base = ply * 128
            var bestVal = -50000, bestMv = 0
            for i in 0..<cnt {
                var bestJ = i, bestS = mvBuf[base + i]
                for j in (i + 1)..<cnt where mvBuf[base + j] > bestS { bestS = mvBuf[base + j]; bestJ = j }
                mvBuf.swapAt(base + bestJ, base + i)
                let mv = bestS & 4095, fromSq = mv >> 6, toSq = mv & 63
                let mover = board[fromSq], cap = board[toSq]
                if cap == 6 || cap == -6 { return 19000 - ply }
                let oldH = hash
                let newP = ((mover == 1 && (toSq >> 3) == 0) || (mover == -1 && (toSq >> 3) == 7)) ? 5 * stm : mover
                board[fromSq] = 0; board[toSq] = newP
                hash = oldH ^ zob[(mover + 6) * 64 + fromSq] ^ zob[(cap + 6) * 64 + toSq] ^ zob[(newP + 6) * 64 + toSq]
                let score = -alphabeta(ply + 1, depth - 1, -beta, -alpha, -stm)
                board[fromSq] = mover; board[toSq] = cap; hash = oldH
                if score > bestVal { bestVal = score; bestMv = mv }
                if score > alpha { alpha = score }
                if alpha >= beta { break }
            }
            ttKey[idx] = key; ttVal[idx] = bestVal; ttDepth[idx] = depth
            ttFlag[idx] = bestVal <= origAlpha ? 3 : (bestVal >= beta ? 2 : 1)
            ttMove[idx] = bestMv
            return bestVal
        }

        let wPcs = [4, 4, 5, 3, 2]
        var ck: Int64 = 0
        for pos in 0..<6 {
            for i in 0..<16384 { ttFlag[i] = 0; ttDepth[i] = -1 }
            for i in 0..<64 { board[i] = 0 }
            board[60] = 6; board[4] = -6
            var prng: Int64 = 1000003 + Int64(pos) * 97777
            for p in wPcs {
                prng = (prng * 1103515245 + 12345) & 2147483647
                var wsq = 32 + Int(prng % 32)
                while board[wsq] != 0 { wsq = 32 + ((wsq + 1) % 32) }
                board[wsq] = p
                prng = (prng * 1103515245 + 12345) & 2147483647
                var bsq = Int(prng % 32)
                while board[bsq] != 0 { bsq = (bsq + 1) % 32 }
                board[bsq] = -p
            }
            for _ in 0..<5 {
                prng = (prng * 1103515245 + 12345) & 2147483647
                var wsq = 32 + Int(prng % 24)
                while board[wsq] != 0 { wsq = 32 + ((wsq + 1) % 24) }
                board[wsq] = 1
                prng = (prng * 1103515245 + 12345) & 2147483647
                var bsq = 8 + Int(prng % 24)
                while board[bsq] != 0 { bsq = 8 + ((bsq + 1) % 24) }
                board[bsq] = -1
            }
            var h: Int64 = 0
            for i in 0..<64 { h ^= zob[(board[i] + 6) * 64 + i] }
            hash = h
            let score = alphabeta(0, 4, -40000, 40000, 1)
            let bestMv = ttMove[Int((hash ^ 3) & 16383)]
            ck = (ck * 31 + Int64(score + 50000) * 17 + Int64(bestMv)) % modV
        }
        print(nodes)
        print(ck)
    }
}
Main.main()
