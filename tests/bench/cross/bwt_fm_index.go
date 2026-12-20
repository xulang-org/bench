package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const n = 16384
	const stride = 64
	const nOcc = (n / stride) + 1
	const nQueries = 40000

	text := make([]int, n)
	var rng int64 = 112233445
	for i := 0; i < n-1; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		if (i & 31) < 16 {
			text[i] = 1 + (int((int64(i)>>1)+(rng&1)) & 3)
		} else {
			text[i] = 1 + int((rng>>8)&3)
		}
	}
	text[n-1] = 0

	sa := make([]int, n)
	rk := make([]int, n)
	tmpSA := make([]int, n)
	tmpRk := make([]int, n)
	cnt := make([]int, n)
	for i := 0; i < n; i++ {
		sa[i] = i
		rk[i] = text[i]
	}

	k := 1
	alpha := 5
	for k < n {
		p := 0
		for i := n - k; i < n; i++ {
			tmpSA[p] = i
			p++
		}
		for i := 0; i < n; i++ {
			if sa[i] >= k {
				tmpSA[p] = sa[i] - k
				p++
			}
		}
		for i := 0; i < alpha; i++ {
			cnt[i] = 0
		}
		for i := 0; i < n; i++ {
			cnt[rk[tmpSA[i]]]++
		}
		for i := 1; i < alpha; i++ {
			cnt[i] += cnt[i-1]
		}
		for i := n - 1; i >= 0; i-- {
			s := tmpSA[i]
			c := rk[s]
			cnt[c]--
			sa[cnt[c]] = s
		}
		tmpRk[sa[0]] = 0
		classes := 1
		for i := 1; i < n; i++ {
			cur := sa[i]
			prev := sa[i-1]
			cur2 := -1
			if cur+k < n {
				cur2 = rk[cur+k]
			}
			prev2 := -1
			if prev+k < n {
				prev2 = rk[prev+k]
			}
			if rk[cur] != rk[prev] || cur2 != prev2 {
				classes++
			}
			tmpRk[cur] = classes - 1
		}
		copy(rk, tmpRk)
		alpha = classes
		if alpha == n {
			break
		}
		k *= 2
	}

	bwt := make([]int, n)
	cTbl := make([]int, 6)
	for i := 0; i < n; i++ {
		s := sa[i]
		ch := text[n-1]
		if s != 0 {
			ch = text[s-1]
		}
		bwt[i] = ch
		cTbl[ch+1]++
	}
	for i := 1; i < 6; i++ {
		cTbl[i] += cTbl[i-1]
	}

	occ := make([]int, nOcc*5)
	var running [5]int
	for i := 0; i < n; i++ {
		if (i & 63) == 0 {
			blk := (i >> 6) * 5
			for s := 0; s < 5; s++ {
				occ[blk+s] = running[s]
			}
		}
		running[bwt[i]]++
	}
	blkEnd := (n >> 6) * 5
	for s := 0; s < 5; s++ {
		occ[blkEnd+s] = running[s]
	}

	var pat [16]int
	var totalMatches int64
	var ck int64
	for qi := 0; qi < nQueries; qi++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		plen := 8 + int((rng>>8)%9)
		if (qi & 3) != 0 {
			rng = (rng*1103515245 + 12345) & 2147483647
			start := int(rng % int64(n-1-plen))
			for i := 0; i < plen; i++ {
				pat[i] = text[start+i]
			}
			if (qi & 7) == 0 {
				pat[plen/2] = 1 + ((pat[plen/2] + 1) & 3)
			}
		} else {
			for i := 0; i < plen; i++ {
				rng = (rng*1103515245 + 12345) & 2147483647
				pat[i] = 1 + int((rng>>8)&3)
			}
		}

		lo := 0
		hi := n
		for pi := plen - 1; pi >= 0 && lo < hi; pi-- {
			ch := pat[pi]
			blkL := (lo >> 6) * 5
			cntL := occ[blkL+ch]
			for idxL := lo &^ 63; idxL < lo; idxL++ {
				if bwt[idxL] == ch {
					cntL++
				}
			}
			blkH := (hi >> 6) * 5
			cntH := occ[blkH+ch]
			for idxH := hi &^ 63; idxH < hi; idxH++ {
				if bwt[idxH] == ch {
					cntH++
				}
			}
			lo = cTbl[ch] + cntL
			hi = cTbl[ch] + cntH
		}
		matches := int64(hi - lo)
		if matches > 0 {
			totalMatches += matches
			ck = (ck*31 + matches*17 + int64(sa[lo])) % modV
		} else {
			ck = (ck*31 + 1) % modV
		}
	}
	fmt.Println(totalMatches)
	fmt.Println(ck)
}
