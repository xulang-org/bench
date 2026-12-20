package main

import "fmt"

func bitrev7(x int) int {
	r := 0
	for i := 0; i < 7; i++ {
		r = (r << 1) | ((x >> i) & 1)
	}
	return r
}

func modQ(a int) int {
	r := a % 3329
	if r < 0 {
		r += 3329
	}
	return r
}

func nttFwd(a []int, off int, zetas []int) {
	k := 1
	for length := 128; length >= 2; length >>= 1 {
		for start := 0; start < 256; start += length * 2 {
			z := zetas[k]
			k++
			for j := start; j < start+length; j++ {
				t := (z * a[off+j+length]) % 3329
				u := a[off+j]
				hi := u + t
				if hi >= 3329 {
					hi -= 3329
				}
				lo := u - t
				if lo < 0 {
					lo += 3329
				}
				a[off+j] = hi
				a[off+j+length] = lo
			}
		}
	}
}

func nttInv(a []int, off int, zetas []int) {
	k := 127
	for length := 2; length <= 128; length <<= 1 {
		for start := 0; start < 256; start += length * 2 {
			z := zetas[k]
			k--
			for j := start; j < start+length; j++ {
				t := a[off+j]
				sum := t + a[off+j+length]
				if sum >= 3329 {
					sum -= 3329
				}
				diff := a[off+j+length] - t
				if diff < 0 {
					diff += 3329
				}
				a[off+j] = sum
				a[off+j+length] = (z * diff) % 3329
			}
		}
	}
	for j := 0; j < 256; j++ {
		a[off+j] = (a[off+j] * 3303) % 3329
	}
}

func basemulAcc(r []int, roff int, a []int, aoff int, b []int, boff int, zetas []int) {
	for i := 0; i < 64; i++ {
		z := zetas[64+i]
		idx0 := i * 4
		a0, a1 := a[aoff+idx0], a[aoff+idx0+1]
		b0, b1 := b[boff+idx0], b[boff+idx0+1]
		c0 := (a0*b0 + ((a1*b1)%3329)*z) % 3329
		c1 := (a0*b1 + a1*b0) % 3329
		r[roff+idx0] = (r[roff+idx0] + c0) % 3329
		r[roff+idx0+1] = (r[roff+idx0+1] + c1) % 3329

		idx1 := idx0 + 2
		a2, a3 := a[aoff+idx1], a[aoff+idx1+1]
		b2, b3 := b[boff+idx1], b[boff+idx1+1]
		nz := 3329 - z
		d0 := (a2*b2 + ((a3*b3)%3329)*nz) % 3329
		d1 := (a2*b3 + a3*b2) % 3329
		r[roff+idx1] = (r[roff+idx1] + d0) % 3329
		r[roff+idx1+1] = (r[roff+idx1+1] + d1) % 3329
	}
}

func main() {
	const modV int64 = 1000000007
	const q = 3329
	const kDim = 3
	const rounds = 800

	var powZ [128]int
	cur := 1
	for i := 0; i < 128; i++ {
		powZ[i] = cur
		cur = (cur * 17) % q
	}
	zetas := make([]int, 128)
	for i := 0; i < 128; i++ {
		zetas[i] = powZ[bitrev7(i)]
	}

	matA := make([]int, kDim*kDim*256)
	vecS := make([]int, kDim*256)
	vecE := make([]int, kDim*256)
	vecT := make([]int, kDim*256)

	var rng int64 = 654321987
	for i := range matA {
		rng = (rng*1103515245 + 12345) & 2147483647
		matA[i] = int((rng >> 8) % q)
	}

	var coeffSum, ck int64
	for rd := 0; rd < rounds; rd++ {
		for i := 0; i < kDim*256; i++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			sv := int(((rng >> 8) & 3) - ((rng >> 10) & 3))
			vecS[i] = modQ(sv)
			rng = (rng*1103515245 + 12345) & 2147483647
			ev := int(((rng >> 8) & 3) - ((rng >> 10) & 3))
			vecE[i] = modQ(ev)
			vecT[i] = 0
		}
		for r := 0; r < kDim; r++ {
			nttFwd(vecS, r*256, zetas)
		}
		for r := 0; r < kDim; r++ {
			for c := 0; c < kDim; c++ {
				basemulAcc(vecT, r*256, matA, (r*kDim+c)*256, vecS, c*256, zetas)
			}
			nttInv(vecT, r*256, zetas)
			for i := 0; i < 256; i++ {
				vecT[r*256+i] = (vecT[r*256+i] + vecE[r*256+i]) % q
			}
		}
		var h int64
		for i, v := range vecT {
			coeffSum += int64(v)
			if (i & 15) == 0 {
				h = (h*131 + int64(v)) % modV
			}
		}
		matA[(rd*17)%(kDim*kDim*256)] = (vecT[0] + vecT[255]) % q
		ck = (ck*31 + h) % modV
	}
	fmt.Println(coeffSum)
	fmt.Println(ck)
}
