struct Main {
    static func clampV(_ v: Int64, _ lo: Int64, _ hi: Int64) -> Int64 {
        v < lo ? lo : (v > hi ? hi : v)
    }

    static func main() {
        let modV: Int64 = 1000000007
        let n = 1024
        let frames = 480

        var dir = [Int64](repeating: 0, count: n)
        var wrap = [Int64](repeating: 0, count: n)
        var grow = [Int64](repeating: 0, count: n)
        var shrink = [Int64](repeating: 256, count: n)
        var basis = [Int64](repeating: -1, count: n)
        var minW = [Int64](repeating: 0, count: n)
        var maxW = [Int64](repeating: 1000000, count: n)
        var minH = [Int64](repeating: 0, count: n)
        var maxH = [Int64](repeating: 1000000, count: n)
        var pad = [Int64](repeating: 0, count: n)
        var gap = [Int64](repeating: 0, count: n)
        var prefW = [Int64](repeating: 0, count: n)
        var prefH = [Int64](repeating: 0, count: n)
        var firstCh = [Int](repeating: -1, count: n)
        var nextSib = [Int](repeating: -1, count: n)
        var measW = [Int64](repeating: 0, count: n)
        var measH = [Int64](repeating: 0, count: n)
        var outX = [Int64](repeating: 0, count: n)
        var outY = [Int64](repeating: 0, count: n)
        var outW = [Int64](repeating: 0, count: n)
        var outH = [Int64](repeating: 0, count: n)

        var lastCh = [Int](repeating: -1, count: n)
        for i in 1..<n {
            let p = (i - 1) / 5
            if firstCh[p] == -1 { firstCh[p] = i } else { nextSib[lastCh[p]] = i }
            lastCh[p] = i
        }
        var rng: Int64 = 55119933
        for i in 0..<n {
            rng = (rng * 1103515245 + 12345) & 2147483647
            dir[i] = rng & 1
            if (i % 7) == 0 { wrap[i] = 1 }
            grow[i] = ((rng >> 2) & 3) * 128
            shrink[i] = 128 + ((rng >> 4) & 3) * 64
            if (rng & 7) == 0 { basis[i] = (20 + ((rng >> 8) % 80)) * 256 }
            pad[i] = Int64(2 + (i & 3) * 2) * 256
            gap[i] = Int64(2 + ((i >> 2) & 3)) * 256
            minW[i] = 8 * 256; minH[i] = 8 * 256
            maxW[i] = 2000 * 256; maxH[i] = 2000 * 256
            if firstCh[i] == -1 {
                prefW[i] = (24 + ((rng >> 6) % 96)) * 256
                prefH[i] = (16 + ((rng >> 10) % 48)) * 256
            }
        }

        var preOrder = [Int](); preOrder.reserveCapacity(n)
        preOrder.append(0)
        var qi = 0
        while qi < preOrder.count {
            let u = preOrder[qi]; qi += 1
            var ch = firstCh[u]
            while ch != -1 { preOrder.append(ch); ch = nextSib[ch] }
        }
        let postOrder = Array(preOrder.reversed())
        var chBuf = [Int](repeating: 0, count: 32)
        var baseBuf = [Int64](repeating: 0, count: 32)
        var totalLaidOut: Int64 = 0, ck: Int64 = 0

        for fr in 0..<frames {
            outX[0] = 0; outY[0] = 0
            outW[0] = Int64(800 + (fr % 60) * 12) * 256
            outH[0] = Int64(600 + (fr % 40) * 8) * 256
            for k in 0..<32 {
                let lid = 256 + ((fr * 29 + k * 23) % (n - 256))
                if firstCh[lid] == -1 { prefW[lid] = Int64(20 + ((fr + k * 7) % 100)) * 256 }
            }

            for u in postOrder {
                let fc = firstCh[u]
                if fc == -1 {
                    measW[u] = clampV(prefW[u], minW[u], maxW[u])
                    measH[u] = clampV(prefH[u], minH[u], maxH[u])
                } else {
                    let isRow = dir[u] == 0
                    let g = gap[u], p2 = pad[u] * 2
                    var mainSum: Int64 = 0, crossMax: Int64 = 0, cnt: Int64 = 0
                    var ch = fc
                    while ch != -1 {
                        let cw = measW[ch], chH = measH[ch]
                        if isRow { mainSum += cw; if chH > crossMax { crossMax = chH } }
                        else { mainSum += chH; if cw > crossMax { crossMax = cw } }
                        cnt += 1; ch = nextSib[ch]
                    }
                    if cnt > 1 { mainSum += g * (cnt - 1) }
                    var rw = isRow ? (mainSum + p2) : (crossMax + p2)
                    var rh = isRow ? (crossMax + p2) : (mainSum + p2)
                    if prefW[u] > 0 { rw = prefW[u] }
                    if prefH[u] > 0 { rh = prefH[u] }
                    measW[u] = clampV(rw, minW[u], maxW[u])
                    measH[u] = clampV(rh, minH[u], maxH[u])
                }
            }

            for u in preOrder {
                let fc = firstCh[u]
                if fc == -1 { continue }
                let isRow = dir[u] == 0, doWrap = wrap[u] == 1
                let pd = pad[u], g = gap[u]
                var innerW = outW[u] - pd * 2; if innerW < 0 { innerW = 0 }
                var innerH = outH[u] - pd * 2; if innerH < 0 { innerH = 0 }
                let availMain = isRow ? innerW : innerH
                let availCross = isRow ? innerH : innerW

                var cnt = 0, ch = fc
                while ch != -1 {
                    chBuf[cnt] = ch
                    var b = basis[ch]
                    if b < 0 { b = isRow ? measW[ch] : measH[ch] }
                    baseBuf[cnt] = b; cnt += 1; ch = nextSib[ch]
                }

                var lineStart = 0, crossCursor = pd
                while lineStart < cnt {
                    var lineEnd = lineStart + 1
                    var usedMain = baseBuf[lineStart]
                    if doWrap {
                        while lineEnd < cnt {
                            let cand = usedMain + g + baseBuf[lineEnd]
                            if cand > availMain { break }
                            usedMain = cand; lineEnd += 1
                        }
                    } else {
                        while lineEnd < cnt { usedMain += g + baseBuf[lineEnd]; lineEnd += 1 }
                    }
                    let freeSpace = availMain - usedMain
                    var sumGrow: Int64 = 0, sumShrinkW: Int64 = 0
                    for k in lineStart..<lineEnd {
                        let cid = chBuf[k]
                        sumGrow += grow[cid]; sumShrinkW += shrink[cid] * baseBuf[k]
                    }
                    var mainCursor = pd, lineCross: Int64 = 0
                    for k in lineStart..<lineEnd {
                        let cid = chBuf[k]
                        var sz = baseBuf[k]
                        if freeSpace > 0 && sumGrow > 0 && grow[cid] > 0 {
                            sz += (freeSpace * grow[cid]) / sumGrow
                        } else if freeSpace < 0 && sumShrinkW > 0 && shrink[cid] > 0 {
                            sz += (freeSpace * shrink[cid] * baseBuf[k]) / sumShrinkW
                            if sz < 0 { sz = 0 }
                        }
                        if isRow {
                            let cw = clampV(sz, minW[cid], maxW[cid])
                            let rawH = (!doWrap && prefH[cid] == 0) ? availCross : measH[cid]
                            let chH = clampV(rawH, minH[cid], maxH[cid])
                            outX[cid] = outX[u] + mainCursor; outY[cid] = outY[u] + crossCursor
                            mainCursor += cw + g; if chH > lineCross { lineCross = chH }
                            outW[cid] = cw; outH[cid] = chH
                        } else {
                            let chH = clampV(sz, minH[cid], maxH[cid])
                            let rawW = (!doWrap && prefW[cid] == 0) ? availCross : measW[cid]
                            let cw = clampV(rawW, minW[cid], maxW[cid])
                            outX[cid] = outX[u] + crossCursor; outY[cid] = outY[u] + mainCursor
                            mainCursor += chH + g; if cw > lineCross { lineCross = cw }
                            outW[cid] = cw; outH[cid] = chH
                        }
                    }
                    crossCursor += lineCross + g; lineStart = lineEnd
                }
            }

            totalLaidOut += Int64(n)
            var h: Int64 = 0
            for i in 0..<n {
                h = (h * 33 + (outX[i] >> 8) + (outY[i] >> 8) * 3 + (outW[i] >> 8) * 7 + (outH[i] >> 8) * 11) % modV
            }
            ck = (ck * 31 + h) % modV
        }
        print(totalLaidOut)
        print(ck)
    }
}
Main.main()
