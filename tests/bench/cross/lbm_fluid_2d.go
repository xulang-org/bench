package main

import (
	"fmt"
	"math"
)

func main() {
	const nx, ny, steps = 64, 64, 140
	const nc = nx * ny
	const omega = 1.0 / 0.8
	const uLid = 0.08

	cx := [9]int{0, 1, 0, -1, 0, 1, -1, -1, 1}
	cy := [9]int{0, 0, 1, 0, -1, 1, 1, -1, -1}
	cxF := [9]float64{0, 1, 0, -1, 0, 1, -1, -1, 1}
	cyF := [9]float64{0, 0, 1, 0, -1, 1, 1, -1, -1}
	opp := [9]int{0, 3, 4, 1, 2, 7, 8, 5, 6}
	wt := [9]float64{4.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0, 1.0 / 36.0}

	solid := make([]int, nc)
	f := make([]float64, nc*9)
	fNext := make([]float64, nc*9)
	uxArr := make([]float64, nc)
	uyArr := make([]float64, nc)

	for y := 0; y < ny; y++ {
		for x := 0; x < nx; x++ {
			idx := y*nx + x
			dx, dy := x-24, y-28
			if x == 0 || x == nx-1 || y == 0 || y == ny-1 || (dx*dx+dy*dy <= 36) {
				solid[idx] = 1
			}
			for d := 0; d < 9; d++ {
				f[idx*9+d] = wt[d]
				fNext[idx*9+d] = wt[d]
			}
		}
	}

	for step := 0; step < steps; step++ {
		idx := 0
		for yi := 0; yi < ny; yi++ {
			for xi := 0; xi < nx; xi++ {
				if solid[idx] == 0 {
					var rho, ux, uy float64
					base := idx * 9
					for d := 0; d < 9; d++ {
						fv := f[base+d]
						rho += fv
						ux += fv * cxF[d]
						uy += fv * cyF[d]
					}
					invRho := 1.0 / rho
					ux *= invRho
					uy *= invRho
					uxArr[idx], uyArr[idx] = ux, uy
					u2 := ux*ux + uy*uy
					for d := 0; d < 9; d++ {
						cu := ux*cxF[d] + uy*cyF[d]
						feq := wt[d] * rho * (1.0 + 3.0*cu + 4.5*cu*cu - 1.5*u2)
						fout := f[base+d]*(1.0-omega) + feq*omega
						nIdx := (yi+cy[d])*nx + (xi + cx[d])
						if solid[nIdx] == 1 {
							fNext[base+opp[d]] = fout
						} else {
							fNext[nIdx*9+d] = fout
						}
					}
				}
				idx++
			}
		}
		yTop := ny - 2
		for xi := 1; xi < nx-1; xi++ {
			cIdx := yTop*nx + xi
			if solid[cIdx] == 0 {
				base := cIdx * 9
				fNext[base+7] -= 6.0 * (1.0 / 36.0) * uLid
				fNext[base+8] += 6.0 * (1.0 / 36.0) * uLid
			}
		}
		copy(f, fNext)
	}

	var keSum, momSum float64
	for yi := 1; yi < ny-1; yi++ {
		for xi := 1; xi < nx-1; xi++ {
			idx := yi*nx + xi
			if solid[idx] == 0 {
				ux, uy := uxArr[idx], uyArr[idx]
				keSum += ux*ux + uy*uy
				momSum += ux + math.Abs(uy)
			}
		}
	}
	fmt.Println(int64(math.Floor(keSum*1000000.0 + 0.5)))
	fmt.Println(int64(math.Floor(momSum*100000.0 + 0.5)))
}
