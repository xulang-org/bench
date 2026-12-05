package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const w, h = 256, 256
	const blocksX, blocksY = 32, 32

	qmat := [64]int64{
		16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55,
		14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
		18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
		49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99,
	}
	zigzag := [64]int{
		0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
		12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
		35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
		58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
	}
	dctC := [64]int64{
		362, 362, 362, 362, 362, 362, 362, 362,
		502, 426, 284, 100, -100, -284, -426, -502,
		473, 196, -196, -473, -473, -196, 196, 473,
		426, -100, -502, -284, 284, 502, 100, -426,
		362, -362, -362, 362, 362, -362, -362, 362,
		284, -502, 100, 426, -426, -100, 502, -284,
		196, -473, 473, -196, -196, 473, -473, 196,
		100, -284, 426, -502, 502, -426, 284, -100,
	}

	img := make([]int64, w*h)
	var rng int64 = 66778899
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			v := ((int64(x)*3 + int64(y)*5) >> 2) + (rng & 31)
			img[y*w+x] = v & 255
		}
	}

	var tmp, coef, zz, recon [64]int64
	var totalRleTokens, ck int64
	for pass := int64(0); pass < 16; pass++ {
		var prevDC int64
		for by := 0; by < blocksY; by++ {
			for bx := 0; bx < blocksX; bx++ {
				baseY, baseX := by*8, bx*8
				for u := 0; u < 8; u++ {
					cuOff := u * 8
					for col := 0; col < 8; col++ {
						var sum int64
						for r := 0; r < 8; r++ {
							px := img[(baseY+r)*w+baseX+col] - 128 + pass
							sum += dctC[cuOff+r] * px
						}
						tmp[u*8+col] = sum / 1024
					}
				}
				for u := 0; u < 8; u++ {
					for v := 0; v < 8; v++ {
						cvOff := v * 8
						var sum int64
						for col := 0; col < 8; col++ {
							sum += tmp[u*8+col] * dctC[cvOff+col]
						}
						val := sum / 1024
						q := qmat[u*8+v]
						if val >= 0 {
							coef[u*8+v] = (val + q/2) / q
						} else {
							coef[u*8+v] = -((-val + q/2) / q)
						}
					}
				}
				for i := 0; i < 64; i++ {
					zz[i] = coef[zigzag[i]]
				}
				dcDiff := zz[0] - prevDC
				prevDC = zz[0]
				bh := dcDiff & 65535
				totalRleTokens++
				lastNZ := 63
				for lastNZ > 0 && zz[lastNZ] == 0 {
					lastNZ--
				}
				var zeros int64
				for i := 1; i <= lastNZ; i++ {
					if zz[i] == 0 {
						zeros++
						if zeros == 16 {
							totalRleTokens++
							bh = (bh*33 + 240) % modV
							zeros = 0
						}
					} else {
						totalRleTokens++
						bh = (bh*33 + (zeros << 8) + (zz[i] & 255)) % modV
						zeros = 0
					}
				}
				if lastNZ < 63 {
					totalRleTokens++
				}
				for i := 0; i < 64; i++ {
					coef[i] *= qmat[i]
				}
				for r := 0; r < 8; r++ {
					for v := 0; v < 8; v++ {
						var sum int64
						for u := 0; u < 8; u++ {
							sum += dctC[u*8+r] * coef[u*8+v]
						}
						tmp[r*8+v] = sum / 1024
					}
				}
				for r := 0; r < 8; r++ {
					for c := 0; c < 8; c++ {
						var sum int64
						for v := 0; v < 8; v++ {
							sum += tmp[r*8+v] * dctC[v*8+c]
						}
						px := (sum / 1024) + 128
						if px < 0 { px = 0 } else if px > 255 { px = 255 }
						recon[r*8+c] = px
					}
				}
				ck = (ck*31 + bh + recon[0] + recon[63]) % modV
			}
		}
	}
	fmt.Printf("%d\n%d\n", totalRleTokens, ck)
}
