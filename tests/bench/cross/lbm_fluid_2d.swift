struct Main {
    static func main() {
        let nx = 64, ny = 64, nc = 64 * 64, steps = 140
        let omega = 1.0 / 0.8, uLid = 0.08

        let cx = [0, 1, 0, -1, 0, 1, -1, -1, 1]
        let cy = [0, 0, 1, 0, -1, 1, 1, -1, -1]
        let cxF = [0.0, 1.0, 0.0, -1.0, 0.0, 1.0, -1.0, -1.0, 1.0]
        let cyF = [0.0, 0.0, 1.0, 0.0, -1.0, 1.0, 1.0, -1.0, -1.0]
        let opp = [0, 3, 4, 1, 2, 7, 8, 5, 6]
        let wt = [4.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0]

        var solid = [Int](repeating: 0, count: nc)
        var f = [Double](repeating: 0.0, count: nc * 9)
        var fNext = [Double](repeating: 0.0, count: nc * 9)
        var uxArr = [Double](repeating: 0.0, count: nc)
        var uyArr = [Double](repeating: 0.0, count: nc)

        for y in 0..<ny {
            for x in 0..<nx {
                let idx = y * nx + x
                let dx = x - 24, dy = y - 28
                if x == 0 || x == nx - 1 || y == 0 || y == ny - 1 || (dx * dx + dy * dy <= 36) {
                    solid[idx] = 1
                }
                for d in 0..<9 {
                    f[idx * 9 + d] = wt[d]
                    fNext[idx * 9 + d] = wt[d]
                }
            }
        }

        for _ in 0..<steps {
            var idx = 0
            for yi in 0..<ny {
                for xi in 0..<nx {
                    if solid[idx] == 0 {
                        var rho = 0.0, ux = 0.0, uy = 0.0
                        let base = idx * 9
                        for d in 0..<9 {
                            let fv = f[base + d]
                            rho += fv
                            ux += fv * cxF[d]
                            uy += fv * cyF[d]
                        }
                        let invRho = 1.0 / rho
                        ux *= invRho; uy *= invRho
                        uxArr[idx] = ux; uyArr[idx] = uy
                        let u2 = ux * ux + uy * uy
                        for d in 0..<9 {
                            let cu = ux * cxF[d] + uy * cyF[d]
                            let feq = wt[d] * rho * (1.0 + 3.0 * cu + 4.5 * cu * cu - 1.5 * u2)
                            let fout = f[base + d] * (1.0 - omega) + feq * omega
                            let nIdx = (yi + cy[d]) * nx + (xi + cx[d])
                            if solid[nIdx] == 1 {
                                fNext[base + opp[d]] = fout
                            } else {
                                fNext[nIdx * 9 + d] = fout
                            }
                        }
                    }
                    idx += 1
                }
            }
            let yTop = ny - 2
            for xi in 1..<(nx - 1) {
                let cIdx = yTop * nx + xi
                if solid[cIdx] == 0 {
                    let base = cIdx * 9
                    fNext[base + 7] -= 6.0 * (1.0 / 36.0) * uLid
                    fNext[base + 8] += 6.0 * (1.0 / 36.0) * uLid
                }
            }
            for k in 0..<(nc * 9) { f[k] = fNext[k] }
        }

        var keSum = 0.0, momSum = 0.0
        for yi in 1..<(ny - 1) {
            for xi in 1..<(nx - 1) {
                let idx = yi * nx + xi
                if solid[idx] == 0 {
                    let ux = uxArr[idx], uy = uyArr[idx]
                    keSum += ux * ux + uy * uy
                    momSum += ux + abs(uy)
                }
            }
        }
        print(Int64((keSum * 1000000.0 + 0.5).rounded(.down)))
        print(Int64((momSum * 100000.0 + 0.5).rounded(.down)))
    }
}
Main.main()
