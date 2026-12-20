package main

import (
	"fmt"
	"math"
)

func expPoly(xIn float64) float64 {
	neg := xIn < 0.0
	x := xIn
	if neg {
		x = -xIn
	}
	const ln2 = 0.6931471805599453
	k := 0
	for x > 0.35 {
		x -= ln2
		k++
	}
	p := 1.0 + x*(1.0+x*(0.5+x*((1.0/6.0)+x*((1.0/24.0)+x*((1.0/120.0)+x*((1.0/720.0)+x*((1.0/5040.0)+x*(1.0/40320.0))))))))
	for i := 0; i < k; i++ {
		p *= 2.0
	}
	if neg {
		return 1.0 / p
	}
	return p
}

func lnPoly(xIn float64) float64 {
	const ln2 = 0.6931471805599453
	x := xIn
	k := 0
	for x > 1.4142135623730951 {
		x *= 0.5
		k++
	}
	for x < 0.7071067811865475 {
		x *= 2.0
		k--
	}
	u := (x - 1.0) / (x + 1.0)
	u2 := u * u
	s := 1.0 + u2*((1.0/3.0)+u2*((1.0/5.0)+u2*((1.0/7.0)+u2*((1.0/9.0)+u2*((1.0/11.0)+u2*(1.0/13.0))))))
	return 2.0*u*s + float64(k)*ln2
}

func cndf(xIn float64) float64 {
	const invSqrt2Pi = 0.3989422804014327
	ax := math.Abs(xIn)
	k := 1.0 / (1.0 + 0.2316419*ax)
	poly := k * (0.319381530 + k*(-0.356563782+k*(1.781477937+k*(-1.821255978+k*1.330274429))))
	pdf := invSqrt2Pi * expPoly(-0.5*ax*ax)
	w := 1.0 - pdf*poly
	if xIn < 0.0 {
		return 1.0 - w
	}
	return w
}

func main() {
	const nOpts = 250000
	var callSum, putSum float64
	var rng int64 = 987654321

	for i := 0; i < nOpts; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		s := 40.0 + float64(rng%8000)*0.01
		rng = (rng*1103515245 + 12345) & 2147483647
		kStrike := 40.0 + float64(rng%8000)*0.01
		rng = (rng*1103515245 + 12345) & 2147483647
		tMat := 0.25 + float64(rng%400)*0.005
		rng = (rng*1103515245 + 12345) & 2147483647
		vol := 0.12 + float64(rng%400)*0.001
		const rate = 0.05

		volSqrtT := vol * math.Sqrt(tMat)
		d1 := (lnPoly(s/kStrike) + (rate+0.5*vol*vol)*tMat) / volSqrtT
		d2 := d1 - volSqrtT
		disc := expPoly(-rate * tMat)

		nD1, nD2 := cndf(d1), cndf(d2)
		callSum += s*nD1 - kStrike*disc*nD2
		putSum += kStrike*disc*(1.0-nD2) - s*(1.0-nD1)
	}
	fmt.Println(int64(math.Floor(callSum*0.01 + 0.5)))
	fmt.Println(int64(math.Floor(putSum*0.01 + 0.5)))
}
