struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let n = 16384
        let nOcc = (n / 64) + 1
        let nQueries = 40000

        var text = [Int](repeating: 0, count: n)
        var rng: Int64 = 112233445
        for i in 0..<(n - 1) {
            rng = (rng * 1103515245 + 12345) & 2147483647
            if (i & 31) < 16 {
                text[i] = 1 + (Int((Int64(i >> 1) + (rng & 1)) & 3))
            } else {
                text[i] = 1 + Int((rng >> 8) & 3)
            }
        }
        text[n - 1] = 0

        var sa = [Int](repeating: 0, count: n)
        var rk = [Int](repeating: 0, count: n)
        var tmpSA = [Int](repeating: 0, count: n)
        var tmpRk = [Int](repeating: 0, count: n)
        var cnt = [Int](repeating: 0, count: n)
        for i in 0..<n {
            sa[i] = i
            rk[i] = text[i]
        }

        var k = 1
        var alpha = 5
        while k < n {
            var p = 0
            for i in (n - k)..<n {
                tmpSA[p] = i
                p += 1
            }
            for i in 0..<n {
                if sa[i] >= k {
                    tmpSA[p] = sa[i] - k
                    p += 1
                }
            }
            for i in 0..<alpha { cnt[i] = 0 }
            for i in 0..<n { cnt[rk[tmpSA[i]]] += 1 }
            for i in 1..<alpha { cnt[i] += cnt[i - 1] }
            var i = n - 1
            while i >= 0 {
                let s = tmpSA[i]
                let c = rk[s]
                cnt[c] -= 1
                sa[cnt[c]] = s
                i -= 1
            }
            tmpRk[sa[0]] = 0
            var classes = 1
            for j in 1..<n {
                let cur = sa[j]
                let prev = sa[j - 1]
                let cur2 = (cur + k < n) ? rk[cur + k] : -1
                let prev2 = (prev + k < n) ? rk[prev + k] : -1
                if rk[cur] != rk[prev] || cur2 != prev2 { classes += 1 }
                tmpRk[cur] = classes - 1
            }
            for j in 0..<n { rk[j] = tmpRk[j] }
            alpha = classes
            if alpha == n { break }
            k *= 2
        }

        var bwt = [Int](repeating: 0, count: n)
        var cTbl = [Int](repeating: 0, count: 6)
        for i in 0..<n {
            let s = sa[i]
            let ch = (s == 0) ? text[n - 1] : text[s - 1]
            bwt[i] = ch
            cTbl[ch + 1] += 1
        }
        for i in 1..<6 { cTbl[i] += cTbl[i - 1] }

        var occ = [Int](repeating: 0, count: nOcc * 5)
        var running = [Int](repeating: 0, count: 5)
        for i in 0..<n {
            if (i & 63) == 0 {
                let blk = (i >> 6) * 5
                for s in 0..<5 { occ[blk + s] = running[s] }
            }
            running[bwt[i]] += 1
        }
        let blkEnd = (n >> 6) * 5
        for s in 0..<5 { occ[blkEnd + s] = running[s] }

        var pat = [Int](repeating: 0, count: 16)
        var totalMatches: Int64 = 0
        var ck: Int64 = 0

        for qi in 0..<nQueries {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let plen = 8 + Int((rng >> 8) % 9)
            if (qi & 3) != 0 {
                rng = (rng * 1103515245 + 12345) & 2147483647
                let start = Int(rng % Int64(n - 1 - plen))
                for i in 0..<plen { pat[i] = text[start + i] }
                if (qi & 7) == 0 { pat[plen / 2] = 1 + ((pat[plen / 2] + 1) & 3) }
            } else {
                for i in 0..<plen {
                    rng = (rng * 1103515245 + 12345) & 2147483647
                    pat[i] = 1 + Int((rng >> 8) & 3)
                }
            }

            var lo = 0
            var hi = n
            var pi = plen - 1
            while pi >= 0 && lo < hi {
                let ch = pat[pi]
                var cntL = occ[(lo >> 6) * 5 + ch]
                for idxL in (lo & ~63)..<lo {
                    if bwt[idxL] == ch { cntL += 1 }
                }
                var cntH = occ[(hi >> 6) * 5 + ch]
                for idxH in (hi & ~63)..<hi {
                    if bwt[idxH] == ch { cntH += 1 }
                }
                lo = cTbl[ch] + cntL
                hi = cTbl[ch] + cntH
                pi -= 1
            }
            let matches = Int64(hi - lo)
            if matches > 0 {
                totalMatches += matches
                ck = (ck * 31 + matches * 17 + Int64(sa[lo])) % modV
            } else {
                ck = (ck * 31 + 1) % modV
            }
        }
        print(totalMatches)
        print(ck)
    }
}
Main.main()
