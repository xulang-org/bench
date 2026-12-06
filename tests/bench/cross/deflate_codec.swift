func revBits(_ val: Int64, _ nbits: Int) -> Int64 {
    var v = val
    var r: Int64 = 0
    for _ in 0..<nbits {
        r = (r << 1) | (v & 1)
        v >>= 1
    }
    return r
}

func putBits(_ out: inout [Int64], _ outLen: inout Int, _ bitBuf: inout Int64, _ bitCnt: inout Int64, _ code: Int64, _ nbits: Int64) {
    var bb = bitBuf | (code << bitCnt)
    var bc = bitCnt + nbits
    while bc >= 8 {
        out[outLen] = bb & 255
        outLen += 1
        bb >>= 8
        bc -= 8
    }
    bitBuf = bb
    bitCnt = bc
}

func getBits(_ inp: [Int64], _ inpLen: Int, _ bytePos: inout Int, _ bitBuf: inout Int64, _ bitCnt: inout Int64, _ nbits: Int64) -> Int64 {
    while bitCnt < nbits {
        var b: Int64 = 0
        if bytePos < inpLen {
            b = inp[bytePos]
            bytePos += 1
        }
        bitBuf |= b << bitCnt
        bitCnt += 8
    }
    let res = bitBuf & ((Int64(1) << nbits) - 1)
    bitBuf >>= nbits
    bitCnt -= nbits
    return res
}

func run() {
    let modV: Int64 = 1000000007
    let blkSize = 16384, nBlocks = 16, htSize = 4096, maxChain = 16
    var symCode = [Int64](repeating: 0, count: 288)
    var symLen = [Int64](repeating: 0, count: 288)
    for s in 0...287 {
        let s64 = Int64(s)
        if s <= 143 { symCode[s] = revBits(48 + s64, 8); symLen[s] = 8 }
        else if s <= 255 { symCode[s] = revBits(400 + (s64 - 144), 9); symLen[s] = 9 }
        else if s <= 279 { symCode[s] = revBits(s64 - 256, 7); symLen[s] = 7 }
        else { symCode[s] = revBits(192 + (s64 - 280), 8); symLen[s] = 8 }
    }

    let lenBase: [Int64] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    let lenExtra: [Int64] = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    let distBase: [Int64] = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
    let distExtra: [Int64] = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

    var decLut = [Int64](repeating: -1, count: 512)
    for s in 0...287 {
        let nb = symLen[s]
        let rc = Int(symCode[s])
        let step = 1 << Int(nb)
        var v = rc
        while v < 512 {
            decLut[v] = (Int64(s) << 4) | nb
            v += step
        }
    }

    var src = [Int64](repeating: 0, count: blkSize)
    var dec = [Int64](repeating: 0, count: blkSize)
    var enc = [Int64](repeating: 0, count: blkSize * 2)
    var head = [Int](repeating: -1, count: htSize)
    var prev = [Int](repeating: -1, count: blkSize)
    var rng: Int64 = 11223344
    var totalBits: Int64 = 0
    var ck: Int64 = 0

    for pass in 0..<4 {
        for bi in 0..<nBlocks {
            for i in 0..<blkSize {
                if (i & 63) < 40 {
                    var v = Int64(97 + ((i + bi * 3 + pass) % 24))
                    if (i & 7) == 0 { v = 32 }
                    if (i & 15) == 15 { v = 58 }
                    src[i] = v
                } else {
                    rng = (rng * 1103515245 + 12345) & 2147483647
                    src[i] = (rng >> 8) & 127
                }
            }
            for i in 0..<htSize { head[i] = -1 }
            var encLen = 0
            var bitBuf: Int64 = 0
            var bitCnt: Int64 = 0
            var pos = 0
            while pos < blkSize {
                var bestLen = 0, bestDist = 0
                if pos + 3 <= blkSize {
                    let h = Int(((src[pos] * 31 + src[pos + 1]) * 31 + src[pos + 2]) & 4095)
                    var cand = head[h]
                    prev[pos] = cand
                    head[h] = pos
                    var steps = 0
                    while cand >= 0 && steps < maxChain {
                        let dist = pos - cand
                        if dist > 0 && dist <= 32768 {
                            let maxL = min(258, blkSize - pos)
                            var ml = 0
                            while ml < maxL && src[cand + ml] == src[pos + ml] { ml += 1 }
                            if ml >= 3 && ml > bestLen {
                                bestLen = ml; bestDist = dist
                                if bestLen == 258 { break }
                            }
                        }
                        cand = prev[cand]
                        steps += 1
                    }
                }
                if bestLen >= 3 {
                    var li = 0
                    while li < 28 && lenBase[li + 1] <= Int64(bestLen) { li += 1 }
                    let lsym = 257 + li
                    putBits(&enc, &encLen, &bitBuf, &bitCnt, symCode[lsym], symLen[lsym])
                    if lenExtra[li] > 0 { putBits(&enc, &encLen, &bitBuf, &bitCnt, Int64(bestLen) - lenBase[li], lenExtra[li]) }
                    var di = 0
                    while di < 29 && distBase[di + 1] <= Int64(bestDist) { di += 1 }
                    putBits(&enc, &encLen, &bitBuf, &bitCnt, revBits(Int64(di), 5), 5)
                    if distExtra[di] > 0 { putBits(&enc, &encLen, &bitBuf, &bitCnt, Int64(bestDist) - distBase[di], distExtra[di]) }
                    let endPos = pos + bestLen
                    var p2 = pos + 1
                    while p2 < endPos && p2 + 3 <= blkSize {
                        let h2 = Int(((src[p2] * 31 + src[p2 + 1]) * 31 + src[p2 + 2]) & 4095)
                        prev[p2] = head[h2]
                        head[h2] = p2
                        p2 += 1
                    }
                    pos = endPos
                } else {
                    let lit = Int(src[pos])
                    putBits(&enc, &encLen, &bitBuf, &bitCnt, symCode[lit], symLen[lit])
                    pos += 1
                }
            }
            putBits(&enc, &encLen, &bitBuf, &bitCnt, symCode[256], symLen[256])
            totalBits += Int64(encLen) * 8 + bitCnt
            if bitCnt > 0 { enc[encLen] = bitBuf & 255; encLen += 1 }

            var bytePos = 0
            bitBuf = 0; bitCnt = 0
            var dpos = 0
            let elen = encLen
            while true {
                while bitCnt < 9 && bytePos < elen {
                    bitBuf |= enc[bytePos] << bitCnt
                    bytePos += 1
                    bitCnt += 8
                }
                let entry = decLut[Int(bitBuf & 511)]
                let sym = entry >> 4
                let nb = entry & 15
                bitBuf >>= nb; bitCnt -= nb
                if sym < 256 {
                    dec[dpos] = sym; dpos += 1
                } else if sym == 256 {
                    break
                } else {
                    let li = Int(sym - 257)
                    var mlen = lenBase[li]
                    if lenExtra[li] > 0 { mlen += getBits(enc, elen, &bytePos, &bitBuf, &bitCnt, lenExtra[li]) }
                    let di = Int(revBits(getBits(enc, elen, &bytePos, &bitBuf, &bitCnt, 5), 5))
                    var mdist = distBase[di]
                    if distExtra[di] > 0 { mdist += getBits(enc, elen, &bytePos, &bitBuf, &bitCnt, distExtra[di]) }
                    for _ in 0..<Int(mlen) { dec[dpos] = dec[dpos - Int(mdist)]; dpos += 1 }
                }
            }
            if dpos != blkSize { return }
            var hBlk = Int64(elen)
            for i in 0..<blkSize {
                if dec[i] != src[i] { return }
                if (i & 7) == 0 { hBlk = (hBlk * 131 + dec[i]) % modV }
            }
            ck = (ck * 31 + hBlk) % modV
        }
    }
    print("\(totalBits)\n\(ck)")
}

run()
