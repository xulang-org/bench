func run() {
    let nFrames = 384, frameLen = 1024, nBiquads = 4
    let b0 = [0.0674552738890719, 0.2928932188134525, 0.1453240415591731, 0.4208077785354328]
    let b1 = [0.1349105477781438, 0.0, -0.2906480831183462, 0.8416155570708656]
    let b2 = [0.0674552738890719, -0.2928932188134525, 0.1453240415591731, 0.4208077785354328]
    let a1 = [-1.1429805025399011, -0.585786437626905, -0.7834512345678901, 0.3695273773512415]
    let a2 = [0.4128015980961886, 0.1715728752538099, 0.3210987654321099, 0.1958157126558319]
    let fir = [0.012, 0.025, 0.044, 0.068, 0.092, 0.114, 0.130, 0.140, 0.140, 0.130, 0.114, 0.092, 0.068, 0.044, 0.025, 0.012]

    var z1 = [Double](repeating: 0.0, count: 8)
    var z2 = [Double](repeating: 0.0, count: 8)
    var histL = [Double](repeating: 0.0, count: 16)
    var histR = [Double](repeating: 0.0, count: 16)
    var hpos = 0
    var bufL = [Double](repeating: 0.0, count: frameLen)
    var bufR = [Double](repeating: 0.0, count: frameLen)
    var rng: Int64 = 987654321
    var peakCrossings: Int64 = 0
    var rmsSum = 0.0

    for fr in 0..<nFrames {
        for s in 0..<frameLen {
            let t1 = ((s * 7 + fr * 13) & 63) - 32
            let t2 = ((s * 19 + fr * 5) & 127) - 64
            rng = (rng * 1103515245 + 12345) & 2147483647
            let noise = Double((rng & 255) - 128) / 2048.0
            bufL[s] = Double(t1) / 32.0 + Double(t2) / 128.0 + noise
            bufR[s] = Double(t2) / 64.0 - Double(t1) / 48.0 - noise
        }
        var sqSum = 0.0
        var prevL = 0.0
        for s in 0..<frameLen {
            var xl = bufL[s]
            var xr = bufR[s]
            for st in 0..<nBiquads {
                let yl = b0[st] * xl + z1[st]
                z1[st] = b1[st] * xl - a1[st] * yl + z2[st]
                z2[st] = b2[st] * xl - a2[st] * yl
                xl = yl
                let rIdx = 4 + st
                let yr = b0[st] * xr + z1[rIdx]
                z1[rIdx] = b1[st] * xr - a1[st] * yr + z2[rIdx]
                z2[rIdx] = b2[st] * xr - a2[st] * yr
                xr = yr
            }
            histL[hpos] = xl
            histR[hpos] = xr
            if (s & 1) == 1 {
                var fl = 0.0
                var frS = 0.0
                for k in 0..<16 {
                    let idx = (hpos - k) & 15
                    let c = fir[k]
                    fl += c * histL[idx]
                    frS += c * histR[idx]
                }
                if (prevL <= 0.0005 && fl > 0.0005) || (prevL >= -0.0005 && fl < -0.0005) {
                    peakCrossings += 1
                }
                prevL = fl
                sqSum += fl * fl + frS * frS
            }
            hpos = (hpos + 1) & 15
        }
        rmsSum += (sqSum / Double(frameLen)).squareRoot()
    }
    print("\(peakCrossings)\n\(Int64((rmsSum * 10000.0 + 0.5).rounded(.down)))")
}

run()
