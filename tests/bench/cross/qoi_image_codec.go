package main

import "fmt"

func main() {
	const (
		modV   int64 = 1000000007
		w            = 256
		h            = 256
		npix         = w * h
		nbytes       = npix * 4
	)
	src := make([]int64, nbytes)
	dec := make([]int64, nbytes)
	enc := make([]int64, 14+npix*5+8)

	var rng int64 = 77889901
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			idx := (y*w + x) * 4
			if y >= 40 && y < 100 && x >= 32 && x < 160 {
				band := int64((x >> 4) & 3)
				src[idx] = 40 + band*20
				src[idx+1] = 120 + band*15
				src[idx+2] = 200 - band*10
				src[idx+3] = 255
			} else if y >= 110 && y < 200 {
				src[idx] = int64((x + y) & 255)
				src[idx+1] = int64((x*2 + y) & 255)
				src[idx+2] = int64((y*2 + (x >> 1)) & 255)
				src[idx+3] = 255
			} else {
				rng = (rng*1103515245 + 12345) & 2147483647
				src[idx] = (int64(x) ^ (rng >> 8)) & 255
				src[idx+1] = (int64(y) ^ (rng >> 12)) & 255
				src[idx+2] = (int64(x+y) ^ (rng >> 16)) & 255
				if (rng & 7) == 0 {
					src[idx+3] = 128 + ((rng >> 4) & 127)
				} else {
					src[idx+3] = 255
				}
			}
		}
	}

	var idxR, idxG, idxB, idxA [64]int64
	var totalEncoded, ck int64
	for pass := int64(0); pass < 16; pass++ {
		for i := 0; i < nbytes; i++ {
			src[i] = (src[i] + ((int64(i) + pass) & 1)) & 255
		}
		enc[0], enc[1], enc[2], enc[3] = 113, 111, 105, 102
		enc[4], enc[5], enc[6], enc[7] = 0, 0, 1, 0
		enc[8], enc[9], enc[10], enc[11] = 0, 0, 1, 0
		enc[12], enc[13] = 4, 0
		ep := 14

		for i := 0; i < 64; i++ {
			idxR[i], idxG[i], idxB[i], idxA[i] = 0, 0, 0, 0
		}
		var pr, pg, pb int64
		var pa int64 = 255
		var run int64

		for p := 0; p < npix; p++ {
			off := p * 4
			r, g, b, a := src[off], src[off+1], src[off+2], src[off+3]
			if r == pr && g == pg && b == pb && a == pa {
				run++
				if run == 62 || p == npix-1 {
					enc[ep] = 192 | (run - 1)
					ep++
					run = 0
				}
			} else {
				if run > 0 {
					enc[ep] = 192 | (run - 1)
					ep++
					run = 0
				}
				hp := (r*3 + g*5 + b*7 + a*11) & 63
				if idxR[hp] == r && idxG[hp] == g && idxB[hp] == b && idxA[hp] == a {
					enc[ep] = hp
					ep++
				} else {
					idxR[hp], idxG[hp], idxB[hp], idxA[hp] = r, g, b, a
					if a == pa {
						vr := r - pr
						if vr > 127 { vr -= 256 } else if vr < -128 { vr += 256 }
						vg := g - pg
						if vg > 127 { vg -= 256 } else if vg < -128 { vg += 256 }
						vb := b - pb
						if vb > 127 { vb -= 256 } else if vb < -128 { vb += 256 }
						vgR, vgB := vr-vg, vb-vg
						if vr > -3 && vr < 2 && vg > -3 && vg < 2 && vb > -3 && vb < 2 {
							enc[ep] = 64 | ((vr + 2) << 4) | ((vg + 2) << 2) | (vb + 2)
							ep++
						} else if vgR > -9 && vgR < 8 && vg > -33 && vg < 32 && vgB > -9 && vgB < 8 {
							enc[ep] = 128 | (vg + 32)
							enc[ep+1] = ((vgR + 8) << 4) | (vgB + 8)
							ep += 2
						} else {
							enc[ep], enc[ep+1], enc[ep+2], enc[ep+3] = 254, r, g, b
							ep += 4
						}
					} else {
						enc[ep], enc[ep+1], enc[ep+2], enc[ep+3], enc[ep+4] = 255, r, g, b, a
						ep += 5
					}
				}
			}
			pr, pg, pb, pa = r, g, b, a
		}
		for i := 0; i < 7; i++ {
			enc[ep+i] = 0
		}
		enc[ep+7] = 1
		ep += 8
		totalEncoded += int64(ep)

		for i := 0; i < 64; i++ {
			idxR[i], idxG[i], idxB[i], idxA[i] = 0, 0, 0, 0
		}
		dp := 14
		var r, g, b int64
		var a int64 = 255
		run = 0
		endLim := ep - 8
		for p := 0; p < npix; p++ {
			if run > 0 {
				run--
			} else if dp < endLim {
				b1 := enc[dp]
				dp++
				if b1 == 254 {
					r, g, b = enc[dp], enc[dp+1], enc[dp+2]
					dp += 3
				} else if b1 == 255 {
					r, g, b, a = enc[dp], enc[dp+1], enc[dp+2], enc[dp+3]
					dp += 4
				} else {
					tag := b1 & 192
					if tag == 0 {
						r, g, b, a = idxR[b1], idxG[b1], idxB[b1], idxA[b1]
					} else if tag == 64 {
						r = (r + ((b1 >> 4) & 3) - 2) & 255
						g = (g + ((b1 >> 2) & 3) - 2) & 255
						b = (b + (b1 & 3) - 2) & 255
					} else if tag == 128 {
						b2 := enc[dp]
						dp++
						vg := (b1 & 63) - 32
						r = (r + vg - 8 + ((b2 >> 4) & 15)) & 255
						g = (g + vg) & 255
						b = (b + vg - 8 + (b2 & 15)) & 255
					} else {
						run = b1 & 63
					}
				}
				hp := (r*3 + g*5 + b*7 + a*11) & 63
				idxR[hp], idxG[hp], idxB[hp], idxA[hp] = r, g, b, a
			}
			off := p * 4
			dec[off], dec[off+1], dec[off+2], dec[off+3] = r, g, b, a
		}

		hSum := int64(ep)
		for i := 0; i < nbytes; i++ {
			if dec[i] != src[i] {
				return
			}
			if (i & 15) == 0 {
				hSum = (hSum*131 + dec[i]) % modV
			}
		}
		ck = (ck*31 + hSum) % modV
	}
	fmt.Printf("%d\n%d\n", totalEncoded, ck)
}
