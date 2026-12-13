package main

import (
	"fmt"
	"os"
)

func main() {
	const modV int64 = 1000000007
	const probBits uint = 12
	const probScale int64 = 4096
	const ransL int64 = 8388608
	const nSym int64 = 64

	var rawW [64]int64
	var freq [64]int64
	var cdf [65]int64
	var symLut [4096]int64

	var rawSum int64 = 0
	var s int64 = 0
	for s < nSym {
		w := (6400 / (s + 4)) + 1
		rawW[s] = w
		rawSum += w
		s += 1
	}
	var used int64 = 0
	s = 0
	for s < nSym {
		f := (rawW[s] * probScale) / rawSum
		if f < 1 {
			f = 1
		}
		freq[s] = f
		used += f
		s += 1
	}
	freq[0] += probScale - used

	cdf[0] = 0
	s = 0
	for s < nSym {
		c0 := cdf[s]
		c1 := c0 + freq[s]
		cdf[s+1] = c1
		k := c0
		for k < c1 {
			symLut[k] = s
			k += 1
		}
		s += 1
	}

	const n int64 = 65536
	const rounds int64 = 20
	src := make([]int64, n)
	dec := make([]int64, n)
	outBytes := make([]byte, n*2+16)

	var rng int64 = 42198765
	var totalCompressed int64 = 0
	var ck int64 = 0
	var r int64 = 0
	for r < rounds {
		var i int64 = 0
		for i < n {
			rng = (rng*1103515245 + 12345) & 2147483647
			slot := (rng >> 10) & 4095
			if (i & 31) == 0 {
				src[i] = (slot + r) & 63
			} else {
				src[i] = symLut[slot]
			}
			i += 1
		}

		state := ransL
		var outLen int64 = 0
		i = n - 1
		for i >= 0 {
			sym := src[i]
			fs := freq[sym]
			xMax := ((ransL >> probBits) << 8) * fs
			for state >= xMax {
				outBytes[outLen] = byte(state & 255)
				outLen += 1
				state >>= 8
			}
			state = (state/fs)*probScale + cdf[sym] + (state % fs)
			i -= 1
		}
		fb := 0
		for fb < 4 {
			outBytes[outLen] = byte(state & 255)
			outLen += 1
			state >>= 8
			fb += 1
		}
		totalCompressed += outLen

		pos := outLen
		pos -= 1
		b3 := int64(outBytes[pos])
		pos -= 1
		b2 := int64(outBytes[pos])
		pos -= 1
		b1 := int64(outBytes[pos])
		pos -= 1
		b0 := int64(outBytes[pos])
		dstate := (b3 << 24) | (b2 << 16) | (b1 << 8) | b0

		var roundCk int64 = 0
		i = 0
		for i < n {
			slot := dstate & 4095
			sym := symLut[slot]
			dec[i] = sym
			dstate = freq[sym]*(dstate>>probBits) + slot - cdf[sym]
			for dstate < ransL {
				pos -= 1
				dstate = (dstate << 8) | int64(outBytes[pos])
			}
			if sym != src[i] {
				os.Exit(2)
			}
			roundCk = (roundCk*31 + sym + 1) % modV
			i += 1
		}
		if pos != 0 || dstate != ransL {
			os.Exit(3)
		}
		ck = (ck*131 + roundCk + outLen) % modV
		r += 1
	}

	fmt.Printf("%d\n%d\n", totalCompressed, ck)
}
