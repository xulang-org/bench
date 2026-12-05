func run() {
    let modV: Int64 = 1000000007
    let w = 256, h = 256, npix = w * h, nbytes = npix * 4
    var src = [Int64](repeating: 0, count: nbytes)
    var dec = [Int64](repeating: 0, count: nbytes)
    var enc = [Int64](repeating: 0, count: 14 + npix * 5 + 8)

    var rng: Int64 = 77889901
    for y in 0..<h {
        for x in 0..<w {
            let idx = (y * w + x) * 4
            if y >= 40 && y < 100 && x >= 32 && x < 160 {
                let band = Int64((x >> 4) & 3)
                src[idx] = 40 + band * 20
                src[idx + 1] = 120 + band * 15
                src[idx + 2] = 200 - band * 10
                src[idx + 3] = 255
            } else if y >= 110 && y < 200 {
                src[idx] = Int64((x + y) & 255)
                src[idx + 1] = Int64((x * 2 + y) & 255)
                src[idx + 2] = Int64((y * 2 + (x >> 1)) & 255)
                src[idx + 3] = 255
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647
                src[idx] = (Int64(x) ^ (rng >> 8)) & 255
                src[idx + 1] = (Int64(y) ^ (rng >> 12)) & 255
                src[idx + 2] = (Int64(x + y) ^ (rng >> 16)) & 255
                src[idx + 3] = ((rng & 7) == 0) ? (128 + ((rng >> 4) & 127)) : 255
            }
        }
    }

    var idxR = [Int64](repeating: 0, count: 64)
    var idxG = [Int64](repeating: 0, count: 64)
    var idxB = [Int64](repeating: 0, count: 64)
    var idxA = [Int64](repeating: 0, count: 64)

    var totalEncoded: Int64 = 0
    var ck: Int64 = 0
    for pass in 0..<16 {
        for i in 0..<nbytes { src[i] = (src[i] + ((Int64(i) + Int64(pass)) & 1)) & 255 }
        enc[0] = 113; enc[1] = 111; enc[2] = 105; enc[3] = 102
        enc[4] = 0; enc[5] = 0; enc[6] = 1; enc[7] = 0
        enc[8] = 0; enc[9] = 0; enc[10] = 1; enc[11] = 0
        enc[12] = 4; enc[13] = 0
        var ep = 14

        for i in 0..<64 { idxR[i] = 0; idxG[i] = 0; idxB[i] = 0; idxA[i] = 0 }
        var pr: Int64 = 0, pg: Int64 = 0, pb: Int64 = 0, pa: Int64 = 255, run: Int64 = 0

        for p in 0..<npix {
            let off = p * 4
            let r = src[off], g = src[off + 1], b = src[off + 2], a = src[off + 3]
            if r == pr && g == pg && b == pb && a == pa {
                run += 1
                if run == 62 || p == npix - 1 {
                    enc[ep] = 192 | (run - 1)
                    ep += 1
                    run = 0
                }
            } else {
                if run > 0 {
                    enc[ep] = 192 | (run - 1)
                    ep += 1
                    run = 0
                }
                let hp = Int((r * 3 + g * 5 + b * 7 + a * 11) & 63)
                if idxR[hp] == r && idxG[hp] == g && idxB[hp] == b && idxA[hp] == a {
                    enc[ep] = Int64(hp)
                    ep += 1
                } else {
                    idxR[hp] = r; idxG[hp] = g; idxB[hp] = b; idxA[hp] = a
                    if a == pa {
                        var vr = r - pr; if vr > 127 { vr -= 256 } else if vr < -128 { vr += 256 }
                        var vg = g - pg; if vg > 127 { vg -= 256 } else if vg < -128 { vg += 256 }
                        var vb = b - pb; if vb > 127 { vb -= 256 } else if vb < -128 { vb += 256 }
                        let vgR = vr - vg, vgB = vb - vg
                        if vr > -3 && vr < 2 && vg > -3 && vg < 2 && vb > -3 && vb < 2 {
                            enc[ep] = 64 | ((vr + 2) << 4) | ((vg + 2) << 2) | (vb + 2)
                            ep += 1
                        } else if vgR > -9 && vgR < 8 && vg > -33 && vg < 32 && vgB > -9 && vgB < 8 {
                            enc[ep] = 128 | (vg + 32)
                            enc[ep + 1] = ((vgR + 8) << 4) | (vgB + 8)
                            ep += 2
                        } else {
                            enc[ep] = 254; enc[ep + 1] = r; enc[ep + 2] = g; enc[ep + 3] = b
                            ep += 4
                        }
                    } else {
                        enc[ep] = 255; enc[ep + 1] = r; enc[ep + 2] = g; enc[ep + 3] = b; enc[ep + 4] = a
                        ep += 5
                    }
                }
            }
            pr = r; pg = g; pb = b; pa = a
        }
        for i in 0..<7 { enc[ep + i] = 0 }
        enc[ep + 7] = 1
        ep += 8
        totalEncoded += Int64(ep)

        for i in 0..<64 { idxR[i] = 0; idxG[i] = 0; idxB[i] = 0; idxA[i] = 0 }
        var dp = 14
        let endLim = ep - 8
        var r: Int64 = 0, g: Int64 = 0, b: Int64 = 0, a: Int64 = 255
        run = 0
        for p in 0..<npix {
            if run > 0 {
                run -= 1
            } else if dp < endLim {
                let b1 = enc[dp]
                dp += 1
                if b1 == 254 {
                    r = enc[dp]; g = enc[dp + 1]; b = enc[dp + 2]; dp += 3
                } else if b1 == 255 {
                    r = enc[dp]; g = enc[dp + 1]; b = enc[dp + 2]; a = enc[dp + 3]; dp += 4
                } else {
                    let tag = b1 & 192
                    if tag == 0 {
                        let ui = Int(b1)
                        r = idxR[ui]; g = idxG[ui]; b = idxB[ui]; a = idxA[ui]
                    } else if tag == 64 {
                        r = (r + ((b1 >> 4) & 3) - 2) & 255
                        g = (g + ((b1 >> 2) & 3) - 2) & 255
                        b = (b + (b1 & 3) - 2) & 255
                    } else if tag == 128 {
                        let b2 = enc[dp]
                        dp += 1
                        let vg = (b1 & 63) - 32
                        r = (r + vg - 8 + ((b2 >> 4) & 15)) & 255
                        g = (g + vg) & 255
                        b = (b + vg - 8 + (b2 & 15)) & 255
                    } else {
                        run = b1 & 63
                    }
                }
                let hp = Int((r * 3 + g * 5 + b * 7 + a * 11) & 63)
                idxR[hp] = r; idxG[hp] = g; idxB[hp] = b; idxA[hp] = a
            }
            let off = p * 4
            dec[off] = r; dec[off + 1] = g; dec[off + 2] = b; dec[off + 3] = a
        }

        var hSum = Int64(ep)
        for i in 0..<nbytes {
            if dec[i] != src[i] { return }
            if (i & 15) == 0 { hSum = (hSum * 131 + dec[i]) % modV }
        }
        ck = (ck * 31 + hSum) % modV
    }
    print("\(totalEncoded)\n\(ck)")
}

run()
