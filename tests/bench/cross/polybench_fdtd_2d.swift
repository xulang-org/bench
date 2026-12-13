struct Main {
    static func main() {
        let nx = 128
        let ny = 128
        let nn = nx * ny
        let tmax = 180
        let invNn = 1.0 / Double(nn)

        var ex = [Double](repeating: 0.0, count: nn)
        var ey = [Double](repeating: 0.0, count: nn)
        var hz = [Double](repeating: 0.0, count: nn)

        var i = 0
        while i < nx {
            var j = 0
            while j < ny {
                let idx = i * ny + j
                ex[idx] = Double(i * (j + 1)) * invNn
                ey[idx] = Double(i * (j + 2)) * invNn
                hz[idx] = Double(i * (j + 3)) * invNn
                j += 1
            }
            i += 1
        }

        var t = 0
        while t < tmax {
            let ft = Double(t) * 0.01
            var j = 0
            while j < ny {
                ey[j] = ft
                j += 1
            }
            i = 1
            while i < nx {
                let base = i * ny
                let prev = base - ny
                j = 0
                while j < ny {
                    ey[base + j] -= 0.5 * (hz[base + j] - hz[prev + j])
                    j += 1
                }
                i += 1
            }
            i = 0
            while i < nx {
                let base = i * ny
                j = 1
                while j < ny {
                    ex[base + j] -= 0.5 * (hz[base + j] - hz[base + j - 1])
                    j += 1
                }
                i += 1
            }
            i = 0
            while i < nx - 1 {
                let base = i * ny
                let nxt = base + ny
                j = 0
                while j < ny - 1 {
                    hz[base + j] -= 0.7 * (ex[base + j + 1] - ex[base + j] + ey[nxt + j] - ey[base + j])
                    j += 1
                }
                i += 1
            }
            t += 1
        }

        var eEnergy = 0.0
        var hzAbs = 0.0
        var k = 0
        while k < nn {
            eEnergy += ex[k] * ex[k] + ey[k] * ey[k]
            hzAbs += abs(hz[k])
            k += 1
        }
        print(Int64((eEnergy * 100.0 + 0.5).rounded(.down)))
        print(Int64((hzAbs * 100.0 + 0.5).rounded(.down)))
    }
}
Main.main()
