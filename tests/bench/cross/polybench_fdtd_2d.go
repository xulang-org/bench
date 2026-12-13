package main

import (
	"fmt"
	"math"
)

func main() {
	const nx int64 = 128
	const ny int64 = 128
	const nn int64 = nx * ny
	const tmax int64 = 180
	invNn := 1.0 / float64(nn)

	ex := make([]float64, nn)
	ey := make([]float64, nn)
	hz := make([]float64, nn)

	var i int64 = 0
	for i < nx {
		var j int64 = 0
		for j < ny {
			idx := i*ny + j
			ex[idx] = float64(i*(j+1)) * invNn
			ey[idx] = float64(i*(j+2)) * invNn
			hz[idx] = float64(i*(j+3)) * invNn
			j += 1
		}
		i += 1
	}

	var t int64 = 0
	for t < tmax {
		ft := float64(t) * 0.01
		var j int64 = 0
		for j < ny {
			ey[j] = ft
			j += 1
		}
		i = 1
		for i < nx {
			base := i * ny
			prev := base - ny
			j = 0
			for j < ny {
				ey[base+j] -= 0.5 * (hz[base+j] - hz[prev+j])
				j += 1
			}
			i += 1
		}
		i = 0
		for i < nx {
			base := i * ny
			j = 1
			for j < ny {
				ex[base+j] -= 0.5 * (hz[base+j] - hz[base+j-1])
				j += 1
			}
			i += 1
		}
		i = 0
		for i < nx-1 {
			base := i * ny
			nxt := base + ny
			j = 0
			for j < ny-1 {
				hz[base+j] -= 0.7 * (ex[base+j+1] - ex[base+j] + ey[nxt+j] - ey[base+j])
				j += 1
			}
			i += 1
		}
		t += 1
	}

	eEnergy := 0.0
	hzAbs := 0.0
	var k int64 = 0
	for k < nn {
		eEnergy += ex[k]*ex[k] + ey[k]*ey[k]
		hzAbs += math.Abs(hz[k])
		k += 1
	}
	fmt.Printf("%d\n%d\n", int64(math.Floor(eEnergy*100.0+0.5)), int64(math.Floor(hzAbs*100.0+0.5)))
}
