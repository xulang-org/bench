func sortSlice(_ arr: inout [Int], _ lo: Int, _ hi: Int) {
    if lo + 1 >= hi { return }
    for i in (lo + 1)..<hi {
        let key = arr[i]
        var j = i - 1
        while j >= lo && arr[j] > key {
            arr[j + 1] = arr[j]
            j -= 1
        }
        arr[j + 1] = key
    }
}

func run() {
    let modV: Int64 = 1000000007
    let n = 4096, rawM = 65536
    var rawU = [Int](repeating: 0, count: rawM)
    var rawV = [Int](repeating: 0, count: rawM)
    var rawDeg = [Int](repeating: 0, count: n)

    var rng: Int64 = 77112233
    for i in 0..<rawM {
        rng = (rng * 1103515245 + 12345) & 2147483647
        var u = 0, v = 0
        if (rng & 3) != 0 {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let base = Int(((rng >> 12) & 7) * 512)
            u = base + Int(rng & 255)
            rng = (rng * 1103515245 + 12345) & 2147483647
            v = base + Int(rng & 255)
        } else {
            u = Int((rng >> 8) & 4095)
            rng = (rng * 1103515245 + 12345) & 2147483647
            v = Int((rng >> 8) & 4095)
        }
        if u == v { v = (v + 1) & 4095 }
        if u > v { let t = u; u = v; v = t }
        rawU[i] = u; rawV[i] = v
        rawDeg[u] += 1; rawDeg[v] += 1
    }

    var uPtr = [Int](repeating: 0, count: n + 1)
    var uCur = [Int](repeating: 0, count: n)
    var acc = 0
    for i in 0..<n { uCur[i] = acc; acc += rawDeg[i]; uPtr[i + 1] = acc }
    var uAdj = [Int](repeating: 0, count: acc)
    for i in 0..<rawM {
        let u = rawU[i], v = rawV[i]
        uAdj[uCur[u]] = v; uCur[u] += 1
        uAdj[uCur[v]] = u; uCur[v] += 1
    }

    var trueDeg = [Int](repeating: 0, count: n)
    var dedupEnd = [Int](repeating: 0, count: n)
    for i in 0..<n {
        let beg = uPtr[i], endP = uPtr[i + 1]
        sortSlice(&uAdj, beg, endP)
        var w = beg, prev = -1
        for r in beg..<endP {
            let val = uAdj[r]
            if val != prev { uAdj[w] = val; w += 1; prev = val }
        }
        dedupEnd[i] = w
        trueDeg[i] = w - beg
    }

    var dirDeg = [Int](repeating: 0, count: n)
    for u in 0..<n {
        let du = trueDeg[u]
        for r in uPtr[u]..<dedupEnd[u] {
            let v = uAdj[r], dv = trueDeg[v]
            if du < dv || (du == dv && u < v) { dirDeg[u] += 1 }
        }
    }

    var rowPtr = [Int](repeating: 0, count: n + 1)
    var dirM = 0
    for i in 0..<n { dirM += dirDeg[i]; rowPtr[i + 1] = dirM }
    var colIdx = [Int](repeating: 0, count: dirM)
    for u in 0..<n {
        let du = trueDeg[u]
        var w = rowPtr[u]
        for r in uPtr[u]..<dedupEnd[u] {
            let v = uAdj[r], dv = trueDeg[v]
            if du < dv || (du == dv && u < v) { colIdx[w] = v; w += 1 }
        }
        sortSlice(&colIdx, rowPtr[u], w)
    }

    var totalTris: Int64 = 0, ck: Int64 = 0
    for pass in 0..<24 {
        var tris: Int64 = 0, h: Int64 = 0
        for u in 0..<n {
            let uBeg = rowPtr[u], uEnd = rowPtr[u + 1]
            for ei in uBeg..<uEnd {
                let v = colIdx[ei]
                var p1 = uBeg, p2 = rowPtr[v]
                let vEnd = rowPtr[v + 1]
                while p1 < uEnd && p2 < vEnd {
                    let a = colIdx[p1], b = colIdx[p2]
                    if a == b {
                        tris += 1
                        h = (h * 33 + Int64(a) + Int64(u) + Int64(pass)) % modV
                        p1 += 1; p2 += 1
                    } else if a < b { p1 += 1 } else { p2 += 1 }
                }
            }
        }
        totalTris += tris
        ck = (ck * 31 + h) % modV
    }
    print("\(totalTris)\n\(ck)")
}

run()
