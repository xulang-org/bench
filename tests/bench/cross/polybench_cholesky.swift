struct Main {
    static func main() {
        let n = 160
        let rounds = 30
        var a = [Double](repeating: 0.0, count: n * n)
        var b = [Double](repeating: 0.0, count: n)
        var y = [Double](repeating: 0.0, count: n)
        var x = [Double](repeating: 0.0, count: n)

        var diagSum = 0.0
        var solSum = 0.0
        var r = 0
        while r < rounds {
            var i = 0
            while i < n {
                b[i] = 1.0 + Double((i + r) % 11) * 0.1
                var j = 0
                while j < i {
                    let v = Double(((i * 31 + j * 17 + r * 13) % 29) - 14) * 0.002
                    a[i * n + j] = v
                    a[j * n + i] = v
                    j += 1
                }
                a[i * n + i] = 10.0 + Double((i * 7 + r * 3) % 19) * 0.1
                i += 1
            }

            i = 0
            while i < n {
                let rowI = i * n
                var j = 0
                while j < i {
                    let rowJ = j * n
                    var s = a[rowI + j]
                    var k = 0
                    while k < j {
                        s -= a[rowI + k] * a[rowJ + k]
                        k += 1
                    }
                    a[rowI + j] = s / a[rowJ + j]
                    j += 1
                }
                var s = a[rowI + i]
                var k = 0
                while k < i {
                    let v = a[rowI + k]
                    s -= v * v
                    k += 1
                }
                a[rowI + i] = s.squareRoot()
                i += 1
            }

            i = 0
            while i < n {
                let rowI = i * n
                var s = b[i]
                var k = 0
                while k < i {
                    s -= a[rowI + k] * y[k]
                    k += 1
                }
                y[i] = s / a[rowI + i]
                i += 1
            }

            i = n - 1
            while i >= 0 {
                var s = y[i]
                var k = i + 1
                while k < n {
                    s -= a[k * n + i] * x[k]
                    k += 1
                }
                x[i] = s / a[i * n + i]
                i -= 1
            }

            i = 0
            while i < n {
                diagSum += a[i * n + i]
                solSum += abs(x[i])
                i += 1
            }
            r += 1
        }

        print(Int64((diagSum * 100.0 + 0.5).rounded(.down)))
        print(Int64((solSum * 1000.0 + 0.5).rounded(.down)))
    }
}
Main.main()
