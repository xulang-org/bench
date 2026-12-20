package main

import (
	"fmt"
	"math"
)

func main() {
	const n int64 = 160
	const rounds int64 = 30
	a := make([]float64, n*n)
	b := make([]float64, n)
	y := make([]float64, n)
	x := make([]float64, n)

	diagSum := 0.0
	solSum := 0.0
	var r int64 = 0
	for r < rounds {
		var i int64 = 0
		for i < n {
			b[i] = 1.0 + float64((i+r)%11)*0.1
			var j int64 = 0
			for j < i {
				v := float64(((i*31+j*17+r*13)%29)-14) * 0.002
				a[i*n+j] = v
				a[j*n+i] = v
				j += 1
			}
			a[i*n+i] = 10.0 + float64((i*7+r*3)%19)*0.1
			i += 1
		}

		i = 0
		for i < n {
			rowI := i * n
			var j int64 = 0
			for j < i {
				rowJ := j * n
				s := a[rowI+j]
				var k int64 = 0
				for k < j {
					s -= a[rowI+k] * a[rowJ+k]
					k += 1
				}
				a[rowI+j] = s / a[rowJ+j]
				j += 1
			}
			s := a[rowI+i]
			var k int64 = 0
			for k < i {
				v := a[rowI+k]
				s -= v * v
				k += 1
			}
			a[rowI+i] = math.Sqrt(s)
			i += 1
		}

		i = 0
		for i < n {
			rowI := i * n
			s := b[i]
			var k int64 = 0
			for k < i {
				s -= a[rowI+k] * y[k]
				k += 1
			}
			y[i] = s / a[rowI+i]
			i += 1
		}

		i = n - 1
		for i >= 0 {
			s := y[i]
			k := i + 1
			for k < n {
				s -= a[k*n+i] * x[k]
				k += 1
			}
			x[i] = s / a[i*n+i]
			i -= 1
		}

		i = 0
		for i < n {
			diagSum += a[i*n+i]
			solSum += math.Abs(x[i])
			i += 1
		}
		r += 1
	}

	fmt.Printf("%d\n%d\n", int64(math.Floor(diagSum*100.0+0.5)), int64(math.Floor(solSum*1000.0+0.5)))
}
