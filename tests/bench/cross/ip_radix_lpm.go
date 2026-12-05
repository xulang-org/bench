package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const nPrefixes = 16384
	const nLookups = 400000
	const maxNodes = 262144

	ch0 := make([]int32, maxNodes)
	ch1 := make([]int32, maxNodes)
	nhop := make([]int32, maxNodes)
	for i := 0; i < maxNodes; i++ {
		ch0[i] = -1
		ch1[i] = -1
		nhop[i] = -1
	}
	var nNodes int32 = 1
	var rng int64 = 77553311

	for pi := 0; pi < nPrefixes; pi++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		hi := rng & 65535
		rng = (rng*1103515245 + 12345) & 2147483647
		lo := rng & 65535
		ip := (hi << 16) | lo
		plen := 8 + int((rng>>16)%25)
		hop := int32(1 + (pi & 1023))

		var cur int32
		limit := 32 - plen
		for b := 31; b >= limit; b-- {
			if ((ip >> b) & 1) == 0 {
				if ch0[cur] == -1 {
					ch0[cur] = nNodes
					nNodes++
				}
				cur = ch0[cur]
			} else {
				if ch1[cur] == -1 {
					ch1[cur] = nNodes
					nNodes++
				}
				cur = ch1[cur]
			}
		}
		nhop[cur] = hop
	}

	var matched, ck int64
	for li := 0; li < nLookups; li++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		hi := rng & 65535
		rng = (rng*1103515245 + 12345) & 2147483647
		lo := rng & 65535
		ip := (hi << 16) | lo

		if (li % 100) == 0 {
			plen := 12 + int((rng>>16)%17)
			hop := int32(1025 + ((li / 100) & 511))
			var cur int32
			limit := 32 - plen
			for b := 31; b >= limit; b-- {
				if ((ip >> b) & 1) == 0 {
					if ch0[cur] == -1 {
						ch0[cur] = nNodes
						nNodes++
					}
					cur = ch0[cur]
				} else {
					if ch1[cur] == -1 {
						ch1[cur] = nNodes
						nNodes++
					}
					cur = ch1[cur]
				}
			}
			nhop[cur] = hop
		}

		var cur int32
		var bestHop int32 = -1
		for b := 31; b >= 0 && cur != -1; b-- {
			if nhop[cur] != -1 {
				bestHop = nhop[cur]
			}
			if ((ip >> b) & 1) == 0 {
				cur = ch0[cur]
			} else {
				cur = ch1[cur]
			}
		}
		if cur != -1 && nhop[cur] != -1 {
			bestHop = nhop[cur]
		}
		if bestHop != -1 {
			matched++
			ck = (ck*31 + int64(bestHop)) % modV
		}
	}
	fmt.Println(matched)
	fmt.Println(ck)
}
