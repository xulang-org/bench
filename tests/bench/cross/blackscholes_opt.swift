struct Main {
    static func expPoly(_ xIn: Double) -> Double {
        let neg = xIn < 0.0
        var x = neg ? -xIn : xIn
        let ln2 = 0.6931471805599453
        var k = 0
        while x > 0.35 { x -= ln2; k += 1 }
        var p = 1.0 + x * (1.0 + x * (0.5 + x * ((1.0 / 6.0) + x * ((1.0 / 24.0) + x * ((1.0 / 120.0) + x * ((1.0 / 720.0) + x * ((1.0 / 5040.0) + x * (1.0 / 40320.0))))))))
        for _ in 0..<k { p *= 2.0 }
        return neg ? 1.0 / p : p
    }

    static func lnPoly(_ xIn: Double) -> Double {
        let ln2 = 0.6931471805599453
        var x = xIn, k = 0
        while x > 1.4142135623730951 { x *= 0.5; k += 1 }
        while x < 0.7071067811865475 { x *= 2.0; k -= 1 }
        let u = (x - 1.0) / (x + 1.0), u2 = u * u
        let s = 1.0 + u2 * ((1.0 / 3.0) + u2 * ((1.0 / 5.0) + u2 * ((1.0 / 7.0) + u2 * ((1.0 / 9.0) + u2 * ((1.0 / 11.0) + u2 * (1.0 / 13.0))))))
        return 2.0 * u * s + Double(k) * ln2
    }

    static func cndf(_ xIn: Double) -> Double {
        let invSqrt2Pi = 0.3989422804014327
        let ax = abs(xIn)
        let k = 1.0 / (1.0 + 0.2316419 * ax)
        let poly = k * (0.319381530 + k * (-0.356563782 + k * (1.781477937 + k * (-1.821255978 + k * 1.330274429))))
        let pdf = invSqrt2Pi * expPoly(-0.5 * ax * ax)
        let w = 1.0 - pdf * poly
        return xIn < 0.0 ? 1.0 - w : w
    }

    static func main() {
        let nOpts = 250000
        var callSum = 0.0, putSum = 0.0
        var rng: Int64 = 987654321

        for _ in 0..<nOpts {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let s = 40.0 + Double(rng % 8000) * 0.01
            rng = (rng * 1103515245 + 12345) & 2147483647
            let kStrike = 40.0 + Double(rng % 8000) * 0.01
            rng = (rng * 1103515245 + 12345) & 2147483647
            let tMat = 0.25 + Double(rng % 400) * 0.005
            rng = (rng * 1103515245 + 12345) & 2147483647
            let vol = 0.12 + Double(rng % 400) * 0.001
            let rate = 0.05

            let volSqrtT = vol * tMat.squareRoot()
            let d1 = (lnPoly(s / kStrike) + (rate + 0.5 * vol * vol) * tMat) / volSqrtT
            let d2 = d1 - volSqrtT
            let disc = expPoly(-rate * tMat)

            let nD1 = cndf(d1), nD2 = cndf(d2)
            callSum += s * nD1 - kStrike * disc * nD2
            putSum += kStrike * disc * (1.0 - nD2) - s * (1.0 - nD1)
        }
        print(Int64((callSum * 0.01 + 0.5).rounded(.down)))
        print(Int64((putSum * 0.01 + 0.5).rounded(.down)))
    }
}
Main.main()
