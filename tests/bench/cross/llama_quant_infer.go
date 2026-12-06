package main

import (
	"fmt"
	"math"
)

func polyExp(x float64) float64 {
	cx := x
	if cx < -20.0 {
		cx = -20.0
	}
	if cx > 0.0 {
		cx = 0.0
	}
	const ln2 = 0.6931471805599453
	const invLn2 = 1.4426950408889634
	k := int64(math.Floor(cx*invLn2 + 0.5))
	r := cx - float64(k)*ln2
	p := 1.0 / 5040.0
	p = 1.0/720.0 + r*p
	p = 1.0/120.0 + r*p
	p = 1.0/24.0 + r*p
	p = 1.0/6.0 + r*p
	p = 0.5 + r*p
	p = 1.0 + r*p
	p = 1.0 + r*p
	for k < 0 {
		p *= 0.5
		k++
	}
	return p
}

func polySin(angle float64) float64 {
	const twoPi = 6.283185307179586
	const pi = 3.141592653589793
	const halfPi = 1.5707963267948966
	x := angle - twoPi*math.Floor(angle/twoPi)
	if x > pi {
		x -= twoPi
	}
	if x > halfPi {
		x = pi - x
	} else if x < -halfPi {
		x = -pi - x
	}
	x2 := x * x
	return x * (1.0 - x2*(1.0/6.0-x2*(1.0/120.0-x2*(1.0/5040.0-x2*(1.0/362880.0-x2/39916800.0)))))
}

func polyCos(angle float64) float64 {
	return polySin(angle + 1.5707963267948966)
}

func rmsnorm(out, x, w []float64, wOff, n int) {
	ss := 0.0
	for i := 0; i < n; i++ {
		v := x[i]
		ss += v * v
	}
	inv := 1.0 / math.Sqrt(ss/float64(n)+1.0e-5)
	for i := 0; i < n; i++ {
		out[i] = x[i] * inv * w[wOff+i]
	}
}

func q8Gemv(out, x []float64, qw []int64, qs []float64, wOff, sOff, rows, cols int) {
	const gs = 16
	gPerRow := cols / gs
	for r := 0; r < rows; r++ {
		acc := 0.0
		rowW := wOff + r*cols
		rowS := sOff + r*gPerRow
		for g := 0; g < gPerRow; g++ {
			base := rowW + g*gs
			dot := 0.0
			for k := 0; k < gs; k++ {
				dot += float64(qw[base+k]) * x[g*gs+k]
			}
			acc += dot * qs[rowS+g]
		}
		out[r] = acc
	}
}

func main() {
	const (
		dim     = 64
		hidden  = 128
		nHeads  = 4
		headDim = 16
		seqLen  = 32
		layers  = 2
		vocab   = 64
		gs      = 16
	)
	var rng int64 = 20261205
	tokEmb := make([]float64, vocab*dim)
	for i := range tokEmb {
		rng = (rng*1103515245 + 12345) & 2147483647
		tokEmb[i] = float64((rng%201)-100) / 1000.0
	}
	rmsW := make([]float64, (layers*2+1)*dim)
	for i := range rmsW {
		rng = (rng*1103515245 + 12345) & 2147483647
		rmsW[i] = 0.8 + float64(rng%41)/100.0
	}
	layerWElems := 4*dim*dim + 3*hidden*dim
	totalW := layers*layerWElems + vocab*dim
	totalS := totalW / gs
	qw := make([]int64, totalW)
	for i := range qw {
		rng = (rng*1103515245 + 12345) & 2147483647
		qw[i] = (rng & 127) - 64
	}
	qs := make([]float64, totalS)
	for i := range qs {
		rng = (rng*1103515245 + 12345) & 2147483647
		qs[i] = (0.5 + float64(rng%51)/100.0) / 512.0
	}

	halfHD := headDim / 2
	ropeCos := make([]float64, seqLen*halfHD)
	ropeSin := make([]float64, seqLen*halfHD)
	for pos := 0; pos < seqLen; pos++ {
		for j := 0; j < halfHD; j++ {
			theta := float64(pos) / float64(int64(1)<<j)
			ropeCos[pos*halfHD+j] = polyCos(theta)
			ropeSin[pos*halfHD+j] = polySin(theta)
		}
	}

	x := make([]float64, dim)
	xb := make([]float64, dim)
	xb2 := make([]float64, dim)
	q := make([]float64, dim)
	k := make([]float64, dim)
	v := make([]float64, dim)
	att := make([]float64, seqLen)
	hb := make([]float64, hidden)
	hb2 := make([]float64, hidden)
	logits := make([]float64, vocab)
	kCache := make([]float64, layers*seqLen*dim)
	vCache := make([]float64, layers*seqLen*dim)

	var argmaxSum int64
	logitSum := 0.0
	token := 7
	invSqrtHD := 1.0 / math.Sqrt(float64(headDim))

	for seqRep := 0; seqRep < 16; seqRep++ {
		token = (token + seqRep*5 + 3) % vocab
		for pos := 0; pos < seqLen; pos++ {
			for i := 0; i < dim; i++ {
				x[i] = tokEmb[token*dim+i]
			}
			for l := 0; l < layers; l++ {
				lwBase := l * layerWElems
				rmAttOff := l * 2 * dim
				rmFfnOff := rmAttOff + dim
				rmsnorm(xb, x, rmsW, rmAttOff, dim)

				wqOff := lwBase
				wkOff := wqOff + dim*dim
				wvOff := wkOff + dim*dim
				woOff := wvOff + dim*dim
				w1Off := woOff + dim*dim
				w2Off := w1Off + hidden*dim
				w3Off := w2Off + dim*hidden

				q8Gemv(q, xb, qw, qs, wqOff, wqOff/gs, dim, dim)
				q8Gemv(k, xb, qw, qs, wkOff, wkOff/gs, dim, dim)
				q8Gemv(v, xb, qw, qs, wvOff, wvOff/gs, dim, dim)

				for h := 0; h < nHeads; h++ {
					baseH := h * headDim
					for j := 0; j < halfHD; j++ {
						cr := ropeCos[pos*halfHD+j]
						sr := ropeSin[pos*halfHD+j]
						i0, i1 := baseH+2*j, baseH+2*j+1
						q0, q1 := q[i0], q[i1]
						q[i0], q[i1] = q0*cr-q1*sr, q0*sr+q1*cr
						k0, k1 := k[i0], k[i1]
						k[i0], k[i1] = k0*cr-k1*sr, k0*sr+k1*cr
					}
				}

				kvOff := (l*seqLen + pos) * dim
				copy(kCache[kvOff:kvOff+dim], k)
				copy(vCache[kvOff:kvOff+dim], v)

				for h := 0; h < nHeads; h++ {
					baseH := h * headDim
					maxA := -1.0e9
					for t := 0; t <= pos; t++ {
						tkOff := (l*seqLen+t)*dim + baseH
						dot := 0.0
						for d := 0; d < headDim; d++ {
							dot += q[baseH+d] * kCache[tkOff+d]
						}
						sc := dot * invSqrtHD
						att[t] = sc
						if sc > maxA {
							maxA = sc
						}
					}
					esum := 0.0
					for t := 0; t <= pos; t++ {
						ev := polyExp(att[t] - maxA)
						att[t] = ev
						esum += ev
					}
					invEsum := 1.0 / esum
					for d := 0; d < headDim; d++ {
						wsum := 0.0
						for t := 0; t <= pos; t++ {
							tvOff := (l*seqLen+t)*dim + baseH
							wsum += (att[t] * invEsum) * vCache[tvOff+d]
						}
						xb[baseH+d] = wsum
					}
				}

				q8Gemv(xb2, xb, qw, qs, woOff, woOff/gs, dim, dim)
				for i := 0; i < dim; i++ {
					x[i] += xb2[i]
				}
				rmsnorm(xb, x, rmsW, rmFfnOff, dim)
				q8Gemv(hb, xb, qw, qs, w1Off, w1Off/gs, hidden, dim)
				q8Gemv(hb2, xb, qw, qs, w3Off, w3Off/gs, hidden, dim)
				for i := 0; i < hidden; i++ {
					v1 := hb[i]
					sig := 0.5 + 0.5*v1/(1.0+math.Abs(v1))
					hb[i] = (v1 * sig) * hb2[i]
				}
				q8Gemv(xb2, hb, qw, qs, w2Off, w2Off/gs, dim, hidden)
				for i := 0; i < dim; i++ {
					x[i] += xb2[i]
				}
			}

			rmsnorm(xb, x, rmsW, layers*2*dim, dim)
			clsOff := layers * layerWElems
			q8Gemv(logits, xb, qw, qs, clsOff, clsOff/gs, vocab, dim)
			bestID := 0
			bestVal := logits[0]
			for i := 1; i < vocab; i++ {
				if logits[i] > bestVal {
					bestVal = logits[i]
					bestID = i
				}
			}
			argmaxSum += int64(bestID)
			logitSum += math.Abs(bestVal)
			token = (bestID + pos + 1) % vocab
		}
	}
	fmt.Printf("%d\n%d\n", argmaxSum, int64(math.Floor(logitSum*1000.0+0.5)))
}
