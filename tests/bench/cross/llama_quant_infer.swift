func polyExp(_ x: Double) -> Double {
    var cx = x
    if cx < -20.0 { cx = -20.0 }
    if cx > 0.0 { cx = 0.0 }
    let ln2 = 0.6931471805599453
    let invLn2 = 1.4426950408889634
    var k = Int64((cx * invLn2 + 0.5).rounded(.down))
    let r = cx - Double(k) * ln2
    var p = 1.0 / 5040.0
    p = 1.0 / 720.0 + r * p
    p = 1.0 / 120.0 + r * p
    p = 1.0 / 24.0 + r * p
    p = 1.0 / 6.0 + r * p
    p = 0.5 + r * p
    p = 1.0 + r * p
    p = 1.0 + r * p
    while k < 0 {
        p *= 0.5
        k += 1
    }
    return p
}

func polySin(_ angle: Double) -> Double {
    let twoPi = 6.283185307179586
    let pi = 3.141592653589793
    let halfPi = 1.5707963267948966
    var x = angle - twoPi * (angle / twoPi).rounded(.down)
    if x > pi { x -= twoPi }
    if x > halfPi { x = pi - x } else if x < -halfPi { x = -pi - x }
    let x2 = x * x
    return x * (1.0 - x2 * (1.0 / 6.0 - x2 * (1.0 / 120.0 - x2 * (1.0 / 5040.0 - x2 * (1.0 / 362880.0 - x2 / 39916800.0)))))
}

func polyCos(_ angle: Double) -> Double {
    return polySin(angle + 1.5707963267948966)
}

func rmsnorm(_ out: inout [Double], _ x: [Double], _ w: [Double], _ wOff: Int, _ n: Int) {
    var ss = 0.0
    for i in 0..<n {
        let v = x[i]
        ss += v * v
    }
    let inv = 1.0 / (ss / Double(n) + 1.0e-5).squareRoot()
    for i in 0..<n {
        out[i] = x[i] * inv * w[wOff + i]
    }
}

func q8Gemv(_ out: inout [Double], _ x: [Double], _ qw: [Int64], _ qs: [Double], _ wOff: Int, _ sOff: Int, _ rows: Int, _ cols: Int) {
    let gs = 16
    let gPerRow = cols / gs
    for r in 0..<rows {
        var acc = 0.0
        let rowW = wOff + r * cols
        let rowS = sOff + r * gPerRow
        for g in 0..<gPerRow {
            let base = rowW + g * gs
            var dot = 0.0
            for k in 0..<gs {
                dot += Double(qw[base + k]) * x[g * gs + k]
            }
            acc += dot * qs[rowS + g]
        }
        out[r] = acc
    }
}

func run() {
    let dim = 64, hidden = 128, nHeads = 4, headDim = 16, seqLen = 32, layers = 2, vocab = 64, gs = 16
    var rng: Int64 = 20261205
    var tokEmb = [Double](repeating: 0.0, count: vocab * dim)
    for i in 0..<tokEmb.count {
        rng = (rng * 1103515245 + 12345) & 2147483647
        tokEmb[i] = Double((rng % 201) - 100) / 1000.0
    }
    var rmsW = [Double](repeating: 0.0, count: (layers * 2 + 1) * dim)
    for i in 0..<rmsW.count {
        rng = (rng * 1103515245 + 12345) & 2147483647
        rmsW[i] = 0.8 + Double(rng % 41) / 100.0
    }
    let layerWElems = 4 * dim * dim + 3 * hidden * dim
    let totalW = layers * layerWElems + vocab * dim
    let totalS = totalW / gs
    var qw = [Int64](repeating: 0, count: totalW)
    for i in 0..<totalW {
        rng = (rng * 1103515245 + 12345) & 2147483647
        qw[i] = (rng & 127) - 64
    }
    var qs = [Double](repeating: 0.0, count: totalS)
    for i in 0..<totalS {
        rng = (rng * 1103515245 + 12345) & 2147483647
        qs[i] = (0.5 + Double(rng % 51) / 100.0) / 512.0
    }

    let halfHD = headDim / 2
    var ropeCos = [Double](repeating: 0.0, count: seqLen * halfHD)
    var ropeSin = [Double](repeating: 0.0, count: seqLen * halfHD)
    for pos in 0..<seqLen {
        for j in 0..<halfHD {
            let theta = Double(pos) / Double(Int64(1) << j)
            ropeCos[pos * halfHD + j] = polyCos(theta)
            ropeSin[pos * halfHD + j] = polySin(theta)
        }
    }

    var x = [Double](repeating: 0.0, count: dim)
    var xb = [Double](repeating: 0.0, count: dim)
    var xb2 = [Double](repeating: 0.0, count: dim)
    var q = [Double](repeating: 0.0, count: dim)
    var k = [Double](repeating: 0.0, count: dim)
    var v = [Double](repeating: 0.0, count: dim)
    var att = [Double](repeating: 0.0, count: seqLen)
    var hb = [Double](repeating: 0.0, count: hidden)
    var hb2 = [Double](repeating: 0.0, count: hidden)
    var logits = [Double](repeating: 0.0, count: vocab)
    var kCache = [Double](repeating: 0.0, count: layers * seqLen * dim)
    var vCache = [Double](repeating: 0.0, count: layers * seqLen * dim)

    var argmaxSum: Int64 = 0
    var logitSum = 0.0
    var token = 7
    let invSqrtHD = 1.0 / Double(headDim).squareRoot()

    for seqRep in 0..<16 {
        token = (token + seqRep * 5 + 3) % vocab
        for pos in 0..<seqLen {
            for i in 0..<dim { x[i] = tokEmb[token * dim + i] }
            for l in 0..<layers {
                let lwBase = l * layerWElems
                let rmAttOff = l * 2 * dim
                let rmFfnOff = rmAttOff + dim
                rmsnorm(&xb, x, rmsW, rmAttOff, dim)

                let wqOff = lwBase
                let wkOff = wqOff + dim * dim
                let wvOff = wkOff + dim * dim
                let woOff = wvOff + dim * dim
                let w1Off = woOff + dim * dim
                let w2Off = w1Off + hidden * dim
                let w3Off = w2Off + dim * hidden

                q8Gemv(&q, xb, qw, qs, wqOff, wqOff / gs, dim, dim)
                q8Gemv(&k, xb, qw, qs, wkOff, wkOff / gs, dim, dim)
                q8Gemv(&v, xb, qw, qs, wvOff, wvOff / gs, dim, dim)

                for h in 0..<nHeads {
                    let baseH = h * headDim
                    for j in 0..<halfHD {
                        let cr = ropeCos[pos * halfHD + j]
                        let sr = ropeSin[pos * halfHD + j]
                        let i0 = baseH + 2 * j
                        let i1 = i0 + 1
                        let q0 = q[i0], q1 = q[i1]
                        q[i0] = q0 * cr - q1 * sr
                        q[i1] = q0 * sr + q1 * cr
                        let k0 = k[i0], k1 = k[i1]
                        k[i0] = k0 * cr - k1 * sr
                        k[i1] = k0 * sr + k1 * cr
                    }
                }

                let kvOff = (l * seqLen + pos) * dim
                for i in 0..<dim {
                    kCache[kvOff + i] = k[i]
                    vCache[kvOff + i] = v[i]
                }

                for h in 0..<nHeads {
                    let baseH = h * headDim
                    var maxA = -1.0e9
                    for t in 0...pos {
                        let tkOff = (l * seqLen + t) * dim + baseH
                        var dot = 0.0
                        for d in 0..<headDim { dot += q[baseH + d] * kCache[tkOff + d] }
                        let sc = dot * invSqrtHD
                        att[t] = sc
                        if sc > maxA { maxA = sc }
                    }
                    var esum = 0.0
                    for t in 0...pos {
                        let ev = polyExp(att[t] - maxA)
                        att[t] = ev
                        esum += ev
                    }
                    let invEsum = 1.0 / esum
                    for d in 0..<headDim {
                        var wsum = 0.0
                        for t in 0...pos {
                            let tvOff = (l * seqLen + t) * dim + baseH
                            wsum += (att[t] * invEsum) * vCache[tvOff + d]
                        }
                        xb[baseH + d] = wsum
                    }
                }

                q8Gemv(&xb2, xb, qw, qs, woOff, woOff / gs, dim, dim)
                for i in 0..<dim { x[i] += xb2[i] }

                rmsnorm(&xb, x, rmsW, rmFfnOff, dim)
                q8Gemv(&hb, xb, qw, qs, w1Off, w1Off / gs, hidden, dim)
                q8Gemv(&hb2, xb, qw, qs, w3Off, w3Off / gs, hidden, dim)
                for i in 0..<hidden {
                    let v1 = hb[i]
                    let sig = 0.5 + 0.5 * v1 / (1.0 + abs(v1))
                    hb[i] = (v1 * sig) * hb2[i]
                }
                q8Gemv(&xb2, hb, qw, qs, w2Off, w2Off / gs, dim, hidden)
                for i in 0..<dim { x[i] += xb2[i] }
            }

            rmsnorm(&xb, x, rmsW, layers * 2 * dim, dim)
            let clsOff = layers * layerWElems
            q8Gemv(&logits, xb, qw, qs, clsOff, clsOff / gs, vocab, dim)
            var bestID = 0
            var bestVal = logits[0]
            for i in 1..<vocab {
                if logits[i] > bestVal {
                    bestVal = logits[i]
                    bestID = i
                }
            }
            argmaxSum += Int64(bestID)
            logitSum += abs(bestVal)
            token = (bestID + pos + 1) % vocab
        }
    }
    print("\(argmaxSum)\n\(Int64((logitSum * 1000.0 + 0.5).rounded(.down)))")
}

run()
