func run() {
    let modV: Int64 = 1000000007
    let w = 256, h = 256, blocksX = 32, blocksY = 32
    let qmat: [Int64] = [
        16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55,
        14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
        18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
        49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99
    ]
    let zigzag: [Int] = [
        0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
        12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
        58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63
    ]
    let dctC: [Int64] = [
        362, 362, 362, 362, 362, 362, 362, 362,
        502, 426, 284, 100, -100, -284, -426, -502,
        473, 196, -196, -473, -473, -196, 196, 473,
        426, -100, -502, -284, 284, 502, 100, -426,
        362, -362, -362, 362, 362, -362, -362, 362,
        284, -502, 100, 426, -426, -100, 502, -284,
        196, -473, 473, -196, -196, 473, -473, 196,
        100, -284, 426, -502, 502, -426, 284, -100
    ]

    var img = [Int64](repeating: 0, count: w * h)
    var rng: Int64 = 66778899
    for y in 0..<h {
        for x in 0..<w {
            rng = (rng * 1103515245 + 12345) & 2147483647
            img[y * w + x] = (Int64((x * 3 + y * 5) >> 2) + (rng & 31)) & 255
        }
    }

    var tmp = [Int64](repeating: 0, count: 64)
    var coef = [Int64](repeating: 0, count: 64)
    var zz = [Int64](repeating: 0, count: 64)
    var recon = [Int64](repeating: 0, count: 64)
    var totalRleTokens: Int64 = 0
    var ck: Int64 = 0

    for pass in 0..<16 {
        var prevDC: Int64 = 0
        for by in 0..<blocksY {
            for bx in 0..<blocksX {
                let baseY = by * 8, baseX = bx * 8
                for u in 0..<8 {
                    let cuOff = u * 8
                    for col in 0..<8 {
                        var sum: Int64 = 0
                        for r in 0..<8 {
                            sum += dctC[cuOff + r] * (img[(baseY + r) * w + baseX + col] - 128 + Int64(pass))
                        }
                        tmp[u * 8 + col] = sum / 1024
                    }
                }
                for u in 0..<8 {
                    for v in 0..<8 {
                        let cvOff = v * 8
                        var sum: Int64 = 0
                        for col in 0..<8 { sum += tmp[u * 8 + col] * dctC[cvOff + col] }
                        let val = sum / 1024
                        let q = qmat[u * 8 + v]
                        coef[u * 8 + v] = (val >= 0) ? ((val + q / 2) / q) : (-((-val + q / 2) / q))
                    }
                }
                for i in 0..<64 { zz[i] = coef[zigzag[i]] }
                let dcDiff = zz[0] - prevDC
                prevDC = zz[0]
                var bh = dcDiff & 65535
                totalRleTokens += 1
                var lastNZ = 63
                while lastNZ > 0 && zz[lastNZ] == 0 { lastNZ -= 1 }
                var zeros: Int64 = 0
                if lastNZ >= 1 {
                    for i in 1...lastNZ {
                        if zz[i] == 0 {
                            zeros += 1
                            if zeros == 16 {
                                totalRleTokens += 1
                                bh = (bh * 33 + 240) % modV
                                zeros = 0
                            }
                        } else {
                            totalRleTokens += 1
                            bh = (bh * 33 + (zeros << 8) + (zz[i] & 255)) % modV
                            zeros = 0
                        }
                    }
                }
                if lastNZ < 63 { totalRleTokens += 1 }
                for i in 0..<64 { coef[i] *= qmat[i] }
                for r in 0..<8 {
                    for v in 0..<8 {
                        var sum: Int64 = 0
                        for u in 0..<8 { sum += dctC[u * 8 + r] * coef[u * 8 + v] }
                        tmp[r * 8 + v] = sum / 1024
                    }
                }
                for r in 0..<8 {
                    for c in 0..<8 {
                        var sum: Int64 = 0
                        for v in 0..<8 { sum += tmp[r * 8 + v] * dctC[v * 8 + c] }
                        var px = (sum / 1024) + 128
                        if px < 0 { px = 0 } else if px > 255 { px = 255 }
                        recon[r * 8 + c] = px
                    }
                }
                ck = (ck * 31 + bh + recon[0] + recon[63]) % modV
            }
        }
    }
    print("\(totalRleTokens)\n\(ck)")
}

run()
