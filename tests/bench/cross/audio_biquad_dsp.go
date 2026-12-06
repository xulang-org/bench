package main

import (
	"fmt"
	"math"
)

func main() {
	const (
		nFrames  = 384
		frameLen = 1024
		nBiquads = 4
	)
	b0 := [4]float64{0.0674552738890719, 0.2928932188134525, 0.1453240415591731, 0.4208077785354328}
	b1 := [4]float64{0.1349105477781438, 0.0, -0.2906480831183462, 0.8416155570708656}
	b2 := [4]float64{0.0674552738890719, -0.2928932188134525, 0.1453240415591731, 0.4208077785354328}
	a1 := [4]float64{-1.1429805025399011, -0.585786437626905, -0.7834512345678901, 0.3695273773512415}
	a2 := [4]float64{0.4128015980961886, 0.1715728752538099, 0.3210987654321099, 0.1958157126558319}
	fir := [16]float64{0.012, 0.025, 0.044, 0.068, 0.092, 0.114, 0.130, 0.140, 0.140, 0.130, 0.114, 0.092, 0.068, 0.044, 0.025, 0.012}

	var z1, z2 [8]float64
	var histL, histR [16]float64
	hpos := 0
	bufL := make([]float64, frameLen)
	bufR := make([]float64, frameLen)

	var rng int64 = 987654321
	var peakCrossings int64
	rmsSum := 0.0

	for fr := 0; fr < nFrames; fr++ {
		for s := 0; s < frameLen; s++ {
			t1 := ((s*7 + fr*13) & 63) - 32
			t2 := ((s*19 + fr*5) & 127) - 64
			rng = (rng*1103515245 + 12345) & 2147483647
			noise := float64((rng&255)-128) / 2048.0
			bufL[s] = float64(t1)/32.0 + float64(t2)/128.0 + noise
			bufR[s] = float64(t2)/64.0 - float64(t1)/48.0 - noise
		}
		sqSum := 0.0
		prevL := 0.0
		for s := 0; s < frameLen; s++ {
			xl := bufL[s]
			xr := bufR[s]
			for st := 0; st < nBiquads; st++ {
				yl := b0[st]*xl + z1[st]
				z1[st] = b1[st]*xl - a1[st]*yl + z2[st]
				z2[st] = b2[st]*xl - a2[st]*yl
				xl = yl
				rIdx := 4 + st
				yr := b0[st]*xr + z1[rIdx]
				z1[rIdx] = b1[st]*xr - a1[st]*yr + z2[rIdx]
				z2[rIdx] = b2[st]*xr - a2[st]*yr
				xr = yr
			}
			histL[hpos] = xl
			histR[hpos] = xr
			if (s & 1) == 1 {
				fl, frS := 0.0, 0.0
				for k := 0; k < 16; k++ {
					idx := (hpos - k) & 15
					c := fir[k]
					fl += c * histL[idx]
					frS += c * histR[idx]
				}
				if (prevL <= 0.0005 && fl > 0.0005) || (prevL >= -0.0005 && fl < -0.0005) {
					peakCrossings++
				}
				prevL = fl
				sqSum += fl*fl + frS*frS
			}
			hpos = (hpos + 1) & 15
		}
		rmsSum += math.Sqrt(sqSum / float64(frameLen))
	}
	fmt.Printf("%d\n%d\n", peakCrossings, int64(math.Floor(rmsSum*10000.0+0.5)))
}
