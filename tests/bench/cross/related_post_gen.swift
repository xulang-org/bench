struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let nPosts = 4000, nTags = 96

        var zipfCDF = [Int64](repeating: 0, count: nTags)
        var wSum: Int64 = 0
        for t in 0..<nTags {
            wSum += Int64(100000 / (t + 4))
            zipfCDF[t] = wSum
        }

        var postTagOff = [Int](repeating: 0, count: nPosts)
        var postTagCnt = [Int](repeating: 0, count: nPosts)
        var postTags = [Int](); postTags.reserveCapacity(nPosts * 6)
        var tagDeg = [Int](repeating: 0, count: nTags)

        var rng: Int64 = 44882211
        for p in 0..<nPosts {
            let offP = postTags.count
            postTagOff[p] = offP
            rng = (rng * 1103515245 + 12345) & 2147483647
            let nt = 3 + Int(rng % 4)
            var added = 0
            while added < nt {
                rng = (rng * 1103515245 + 12345) & 2147483647
                let rval = rng % wSum
                var lo = 0, hi = nTags - 1
                while lo < hi {
                    let mid = (lo + hi) / 2
                    if zipfCDF[mid] <= rval { lo = mid + 1 } else { hi = mid }
                }
                var dup = false
                for k in 0..<added where postTags[offP + k] == lo { dup = true; break }
                if !dup {
                    postTags.append(lo)
                    tagDeg[lo] += 1
                    added += 1
                }
            }
            postTagCnt[p] = added
        }

        var tagHead = [Int](repeating: 0, count: nTags + 1)
        var acc = 0
        for t in 0..<nTags { tagHead[t] = acc; acc += tagDeg[t] }
        tagHead[nTags] = acc

        var tagPosts = [Int](repeating: 0, count: acc)
        var tagCur = Array(tagHead[0..<nTags])
        for p in 0..<nPosts {
            let offP = postTagOff[p], cntP = postTagCnt[p]
            for k in 0..<cntP {
                let tg = postTags[offP + k]
                tagPosts[tagCur[tg]] = p; tagCur[tg] += 1
            }
        }

        var counts = [Int64](repeating: 0, count: nPosts)
        var seen = [Int](repeating: -1, count: nPosts)
        var touched = [Int](repeating: 0, count: nPosts)
        var totalPairs: Int64 = 0, ck: Int64 = 0
        let mults: [Int64] = [1, 3, 5, 7, 11]

        for p in 0..<nPosts {
            let offP = postTagOff[p], cntP = postTagCnt[p]
            var nTouched = 0
            for k in 0..<cntP {
                let tg = postTags[offP + k]
                for j in tagHead[tg]..<tagHead[tg + 1] {
                    let q = tagPosts[j]
                    if q != p {
                        if seen[q] != p {
                            seen[q] = p; counts[q] = 1; touched[nTouched] = q; nTouched += 1
                        } else {
                            counts[q] += 1
                        }
                    }
                }
            }
            var id0 = -1, id1 = -1, id2 = -1, id3 = -1, id4 = -1
            var s0: Int64 = 0, s1: Int64 = 0, s2: Int64 = 0, s3: Int64 = 0, s4: Int64 = 0
            for ti in 0..<nTouched {
                let q = touched[ti]
                let key = counts[q] * 100000 + Int64(50000 - q)
                if key > s0 {
                    s4 = s3; id4 = id3; s3 = s2; id3 = id2; s2 = s1; id2 = id1; s1 = s0; id1 = id0; s0 = key; id0 = q
                } else if key > s1 {
                    s4 = s3; id4 = id3; s3 = s2; id3 = id2; s2 = s1; id2 = id1; s1 = key; id1 = q
                } else if key > s2 {
                    s4 = s3; id4 = id3; s3 = s2; id3 = id2; s2 = key; id2 = q
                } else if key > s3 {
                    s4 = s3; id4 = id3; s3 = key; id3 = q
                } else if key > s4 {
                    s4 = key; id4 = q
                }
            }
            var h: Int64 = 0
            if id0 != -1 { totalPairs += 1; h += Int64(id0 + 1) * counts[id0] * mults[0] }
            if id1 != -1 { totalPairs += 1; h += Int64(id1 + 1) * counts[id1] * mults[1] }
            if id2 != -1 { totalPairs += 1; h += Int64(id2 + 1) * counts[id2] * mults[2] }
            if id3 != -1 { totalPairs += 1; h += Int64(id3 + 1) * counts[id3] * mults[3] }
            if id4 != -1 { totalPairs += 1; h += Int64(id4 + 1) * counts[id4] * mults[4] }
            ck = (ck * 31 + h) % modV
        }
        print(totalPairs)
        print(ck)
    }
}
Main.main()
