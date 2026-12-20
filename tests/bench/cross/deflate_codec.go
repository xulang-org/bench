package main

import "fmt"

func revBits(val int64, nbits int) int64 {
	v := val
	var r int64
	for i := 0; i < nbits; i++ {
		r = (r << 1) | (v & 1)
		v >>= 1
	}
	return r
}

func putBits(out []int64, outLen, bitBuf, bitCnt *int64, code int64, nbits int64) {
	bb := *bitBuf | (code << *bitCnt)
	bc := *bitCnt + nbits
	for bc >= 8 {
		out[*outLen] = bb & 255
		*outLen++
		bb >>= 8
		bc -= 8
	}
	*bitBuf = bb
	*bitCnt = bc
}

func getBits(inp []int64, inpLen int64, bytePos, bitBuf, bitCnt *int64, nbits int64) int64 {
	for *bitCnt < nbits {
		var b int64
		if *bytePos < inpLen {
			b = inp[*bytePos]
			*bytePos++
		}
		*bitBuf |= b << *bitCnt
		*bitCnt += 8
	}
	res := *bitBuf & ((int64(1) << nbits) - 1)
	*bitBuf >>= nbits
	*bitCnt -= nbits
	return res
}

func main() {
	const (
		modV     int64 = 1000000007
		blkSize        = 16384
		nBlocks        = 16
		htSize         = 4096
		maxChain       = 16
	)
	var symCode, symLen [288]int64
	for s := int64(0); s <= 287; s++ {
		if s <= 143 {
			symCode[s] = revBits(48+s, 8)
			symLen[s] = 8
		} else if s <= 255 {
			symCode[s] = revBits(400+(s-144), 9)
			symLen[s] = 9
		} else if s <= 279 {
			symCode[s] = revBits(s-256, 7)
			symLen[s] = 7
		} else {
			symCode[s] = revBits(192+(s-280), 8)
			symLen[s] = 8
		}
	}

	lenBase := [29]int64{3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258}
	lenExtra := [29]int64{0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0}
	distBase := [30]int64{1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577}
	distExtra := [30]int64{0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13}

	decLut := make([]int64, 512)
	for i := range decLut {
		decLut[i] = -1
	}
	for s := int64(0); s <= 287; s++ {
		nb := symLen[s]
		rc := symCode[s]
		step := int64(1) << nb
		for v := rc; v < 512; v += step {
			decLut[v] = (s << 4) | nb
		}
	}

	src := make([]int64, blkSize)
	dec := make([]int64, blkSize)
	enc := make([]int64, blkSize*2)
	head := make([]int, htSize)
	prev := make([]int, blkSize)

	var rng int64 = 11223344
	var totalBits, ck int64

	for pass := 0; pass < 4; pass++ {
		for bi := 0; bi < nBlocks; bi++ {
			for i := 0; i < blkSize; i++ {
				if (i & 63) < 40 {
					v := int64(97 + ((i + bi*3 + pass) % 24))
					if (i & 7) == 0 { v = 32 }
					if (i & 15) == 15 { v = 58 }
					src[i] = v
				} else {
					rng = (rng*1103515245 + 12345) & 2147483647
					src[i] = (rng >> 8) & 127
				}
			}
			for i := range head {
				head[i] = -1
			}
			var encLen, bitBuf, bitCnt int64
			pos := 0
			for pos < blkSize {
				bestLen := 0
				bestDist := 0
				if pos+3 <= blkSize {
					h := ((src[pos]*31 + src[pos+1])*31 + src[pos+2]) & 4095
					cand := head[h]
					prev[pos] = cand
					head[h] = pos
					steps := 0
					for cand >= 0 && steps < maxChain {
						dist := pos - cand
						if dist > 0 && dist <= 32768 {
							ml := 0
							maxL := blkSize - pos
							if maxL > 258 { maxL = 258 }
							for ml < maxL && src[cand+ml] == src[pos+ml] {
								ml++
							}
							if ml >= 3 && ml > bestLen {
								bestLen = ml
								bestDist = dist
								if bestLen == 258 {
									break
								}
							}
						}
						cand = prev[cand]
						steps++
					}
				}
				if bestLen >= 3 {
					li := 0
					for li < 28 && lenBase[li+1] <= int64(bestLen) {
						li++
					}
					lsym := 257 + li
					putBits(enc, &encLen, &bitBuf, &bitCnt, symCode[lsym], symLen[lsym])
					if lenExtra[li] > 0 {
						putBits(enc, &encLen, &bitBuf, &bitCnt, int64(bestLen)-lenBase[li], lenExtra[li])
					}
					di := 0
					for di < 29 && distBase[di+1] <= int64(bestDist) {
						di++
					}
					putBits(enc, &encLen, &bitBuf, &bitCnt, revBits(int64(di), 5), 5)
					if distExtra[di] > 0 {
						putBits(enc, &encLen, &bitBuf, &bitCnt, int64(bestDist)-distBase[di], distExtra[di])
					}
					endPos := pos + bestLen
					for p2 := pos + 1; p2 < endPos && p2+3 <= blkSize; p2++ {
						h2 := ((src[p2]*31 + src[p2+1])*31 + src[p2+2]) & 4095
						prev[p2] = head[h2]
						head[h2] = p2
					}
					pos = endPos
				} else {
					lit := src[pos]
					putBits(enc, &encLen, &bitBuf, &bitCnt, symCode[lit], symLen[lit])
					pos++
				}
			}
			putBits(enc, &encLen, &bitBuf, &bitCnt, symCode[256], symLen[256])
			totalBits += encLen*8 + bitCnt
			if bitCnt > 0 {
				enc[encLen] = bitBuf & 255
				encLen++
			}

			var bytePos int64
			bitBuf = 0
			bitCnt = 0
			dpos := 0
			elen := encLen
			for {
				for bitCnt < 9 && bytePos < elen {
					bitBuf |= enc[bytePos] << bitCnt
					bytePos++
					bitCnt += 8
				}
				entry := decLut[bitBuf&511]
				sym := entry >> 4
				nb := entry & 15
				bitBuf >>= nb
				bitCnt -= nb
				if sym < 256 {
					dec[dpos] = sym
					dpos++
				} else if sym == 256 {
					break
				} else {
					li := sym - 257
					mlen := lenBase[li]
					if lenExtra[li] > 0 {
						mlen += getBits(enc, elen, &bytePos, &bitBuf, &bitCnt, lenExtra[li])
					}
					di := revBits(getBits(enc, elen, &bytePos, &bitBuf, &bitCnt, 5), 5)
					mdist := distBase[di]
					if distExtra[di] > 0 {
						mdist += getBits(enc, elen, &bytePos, &bitBuf, &bitCnt, distExtra[di])
					}
					for k := int64(0); k < mlen; k++ {
						dec[dpos] = dec[dpos-int(mdist)]
						dpos++
					}
				}
			}
			if dpos != blkSize {
				return
			}
			hBlk := elen
			for i := 0; i < blkSize; i++ {
				if dec[i] != src[i] {
					return
				}
				if (i & 7) == 0 {
					hBlk = (hBlk*131 + dec[i]) % modV
				}
			}
			ck = (ck*31 + hBlk) % modV
		}
	}
	fmt.Printf("%d\n%d\n", totalBits, ck)
}
