struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let nNodes = 5, maxLog = 32768, nTicks = 24000, qCap = 128

        var role = [Int](repeating: 0, count: nNodes)
        var term = [Int](repeating: 0, count: nNodes)
        var votedFor = [Int](repeating: -1, count: nNodes)
        var votesGot = [Int](repeating: 0, count: nNodes)
        var elecTimer = [Int](repeating: 0, count: nNodes)
        for i in 0..<nNodes { elecTimer[i] = 5 + i * 3 }
        var commitIdx = [Int](repeating: 0, count: nNodes)
        var lastApplied = [Int](repeating: 0, count: nNodes)
        var logLen = [Int](repeating: 1, count: nNodes)
        var isolated = [Int](repeating: 0, count: nNodes)

        var logTerm = [Int](repeating: 0, count: nNodes * maxLog)
        var logCmd = [Int64](repeating: 0, count: nNodes * maxLog)
        var nextIdx = [Int](repeating: 1, count: nNodes * nNodes)
        var matchIdx = [Int](repeating: 0, count: nNodes * nNodes)
        var kv = [Int64](repeating: 0, count: nNodes * 64)

        var mType = [Int](repeating: 0, count: qCap)
        var mSrc = [Int](repeating: 0, count: qCap)
        var mDst = [Int](repeating: 0, count: qCap)
        var mTerm = [Int](repeating: 0, count: qCap)
        var mA = [Int](repeating: 0, count: qCap)
        var mB = [Int](repeating: 0, count: qCap)
        var mC = [Int](repeating: 0, count: qCap)
        var mD = [Int64](repeating: 0, count: qCap)
        var mE = [Int](repeating: 0, count: qCap)
        var mDeliver = [Int](repeating: -1, count: qCap)

        func enqueue(_ mt: Int, _ src: Int, _ dst: Int, _ mterm: Int, _ ma: Int, _ mb: Int, _ mc: Int, _ md: Int64, _ me: Int, _ del: Int) {
            for s in 0..<qCap where mDeliver[s] == -1 {
                mType[s] = mt; mSrc[s] = src; mDst[s] = dst; mTerm[s] = mterm
                mA[s] = ma; mB[s] = mb; mC[s] = mc; mD[s] = md; mE[s] = me; mDeliver[s] = del
                return
            }
        }

        var rng: Int64 = 718293045
        var totalCommitted: Int64 = 0, ck: Int64 = 0
        var curLeader = -1

        for tick in 0..<nTicks {
            for ni in 0..<nNodes { isolated[ni] = 0 }
            if (tick % 500) >= 220 && (tick % 500) < 280 {
                let epoch = tick / 500, bad1 = (epoch * 2) % nNodes
                isolated[bad1] = 1
                if (epoch & 1) == 0 { isolated[(bad1 + 1) % nNodes] = 1 }
            }
            if curLeader != -1 && role[curLeader] == 2 && isolated[curLeader] == 0 {
                if logLen[curLeader] - commitIdx[curLeader] < 16 && logLen[curLeader] < maxLog - 2 {
                    rng = (rng * 1103515245 + 12345) & 2147483647
                    let op = rng % 3, key = (rng >> 8) & 63, val = 1 + ((rng >> 14) % 997)
                    let idx = logLen[curLeader]
                    logTerm[curLeader * maxLog + idx] = term[curLeader]
                    logCmd[curLeader * maxLog + idx] = op * 640000 + key * 10000 + val
                    logLen[curLeader] = idx + 1
                    matchIdx[curLeader * nNodes + curLeader] = idx
                }
            }
            for qi in 0..<qCap {
                if mDeliver[qi] != -1 && mDeliver[qi] <= tick {
                    let mt = mType[qi], src = mSrc[qi], dst = mDst[qi], mterm = mTerm[qi]
                    let ma = mA[qi], mb = mB[qi], mc = mC[qi], md = mD[qi], me = mE[qi]
                    mDeliver[qi] = -1
                    if isolated[src] == 0 && isolated[dst] == 0 {
                        if mterm > term[dst] {
                            term[dst] = mterm; role[dst] = 0; votedFor[dst] = -1
                            if dst == curLeader { curLeader = -1 }
                        }
                        if mt == 0 {
                            let myLi = logLen[dst] - 1, myLt = logTerm[dst * maxLog + myLi]
                            let up = (mb > myLt) || (mb == myLt && ma >= myLi)
                            var granted = 0
                            if mterm >= term[dst] && (votedFor[dst] == -1 || votedFor[dst] == src) && up {
                                votedFor[dst] = src; elecTimer[dst] = 18 + ((dst * 3 + (tick & 7)) % 7); granted = 1
                            }
                            enqueue(1, dst, src, term[dst], granted, 0, 0, 0, 0, tick + 1)
                        } else if mt == 1 {
                            if role[dst] == 1 && mterm == term[dst] && ma == 1 {
                                votesGot[dst] += 1
                                if votesGot[dst] >= 3 {
                                    role[dst] = 2; curLeader = dst
                                    for p in 0..<nNodes {
                                        nextIdx[dst * nNodes + p] = logLen[dst]
                                        matchIdx[dst * nNodes + p] = (p == dst) ? logLen[dst] - 1 : 0
                                    }
                                }
                            }
                        } else if mt == 2 {
                            var ok = 0, ackIdx = logLen[dst] - 1
                            if mterm >= term[dst] {
                                role[dst] = 0; elecTimer[dst] = 12 + ((dst * 5 + (tick & 7)) % 8)
                                if ma < logLen[dst] && logTerm[dst * maxLog + ma] == mb {
                                    ok = 1
                                    if mc > 0 {
                                        let niIdx = ma + 1
                                        if niIdx < maxLog {
                                            logTerm[dst * maxLog + niIdx] = mc; logCmd[dst * maxLog + niIdx] = md
                                            logLen[dst] = niIdx + 1
                                        }
                                        ackIdx = ma + 1
                                    } else { ackIdx = ma }
                                    let newC = min(me, logLen[dst] - 1)
                                    if newC > commitIdx[dst] { commitIdx[dst] = newC }
                                } else if ma < logLen[dst] { ackIdx = ma }
                            }
                            enqueue(3, dst, src, term[dst], ok, ackIdx, 0, 0, 0, tick + 1)
                        } else if role[dst] == 2 && mterm == term[dst] {
                            let idxP = dst * nNodes + src
                            if ma == 1 {
                                if mb > matchIdx[idxP] { matchIdx[idxP] = mb }
                                if mb + 1 > nextIdx[idxP] { nextIdx[idxP] = mb + 1 }
                                var nn = logLen[dst] - 1
                                while nn > commitIdx[dst] {
                                    if logTerm[dst * maxLog + nn] == term[dst] {
                                        var cnt = 0
                                        for p in 0..<nNodes where matchIdx[dst * nNodes + p] >= nn { cnt += 1 }
                                        if cnt >= 3 { commitIdx[dst] = nn; break }
                                    }
                                    nn -= 1
                                }
                            } else {
                                if mb > 0 && mb < nextIdx[idxP] { nextIdx[idxP] = mb }
                                else if nextIdx[idxP] > 1 { nextIdx[idxP] -= 1 }
                            }
                        }
                    }
                }
            }
            for nd in 0..<nNodes {
                if role[nd] == 2 {
                    for p in 0..<nNodes where p != nd {
                        let nx = nextIdx[nd * nNodes + p], pi = nx - 1, pt = logTerm[nd * maxLog + pi]
                        let et = nx < logLen[nd] ? logTerm[nd * maxLog + nx] : 0
                        let ec: Int64 = nx < logLen[nd] ? logCmd[nd * maxLog + nx] : 0
                        enqueue(2, nd, p, term[nd], pi, pt, et, ec, commitIdx[nd], tick + 1)
                    }
                } else {
                    elecTimer[nd] -= 1
                    if elecTimer[nd] <= 0 {
                        term[nd] += 1; role[nd] = 1; votedFor[nd] = nd; votesGot[nd] = 1
                        elecTimer[nd] = 25 + ((nd * 5 + (tick & 7)) % 9)
                        let li = logLen[nd] - 1, lt = logTerm[nd * maxLog + li]
                        for p in 0..<nNodes where p != nd {
                            enqueue(0, nd, p, term[nd], li, lt, 0, 0, 0, tick + 1)
                        }
                    }
                }
                while lastApplied[nd] < commitIdx[nd] {
                    lastApplied[nd] += 1
                    let ai = lastApplied[nd], cmd = logCmd[nd * maxLog + ai]
                    let op = cmd / 640000, rem = cmd % 640000, key = Int(rem / 10000), val = rem % 10000
                    let kidx = nd * 64 + key
                    if op == 0 { kv[kidx] = val }
                    else if op == 1 { kv[kidx] = (kv[kidx] + val) % 1000000 }
                    else { kv[kidx] ^= val }
                    totalCommitted += 1
                    ck = (ck * 31 + Int64(nd * 7 + ai) + kv[kidx]) % modV
                }
            }
        }
        print(totalCommitted)
        print(ck)
    }
}
Main.main()
