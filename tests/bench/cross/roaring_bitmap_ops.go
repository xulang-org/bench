package main

import (
	"fmt"
	"math/bits"
)

const (
	modV     int64 = 1000000007
	nChunks  int64 = 64
	words    int64 = 64
	arrayMax int64 = 64
	nMaps    int64 = 48
)

func bitsToArray(bpool []uint64, boff int64, arr []int64, aoff int64) int64 {
	var cnt int64 = 0
	var w int64 = 0
	for w < words {
		word := bpool[boff+w]
		for word != 0 {
			tz := int64(bits.TrailingZeros64(word))
			arr[aoff+cnt] = w*64 + tz
			cnt += 1
			word &= word - 1
		}
		w += 1
	}
	return cnt
}

func cCopy(kind, alen, arr []int64, bpool []uint64, src, dst int64) {
	k := kind[src]
	kind[dst] = k
	alen[dst] = alen[src]
	so, doff := src*64, dst*64
	if k == 1 {
		n := alen[src]
		var i int64 = 0
		for i < n {
			arr[doff+i] = arr[so+i]
			i += 1
		}
	} else if k == 2 {
		var w int64 = 0
		for w < words {
			bpool[doff+w] = bpool[so+w]
			w += 1
		}
	}
}

func cAnd(kind, alen, arr []int64, bpool []uint64, ia, ib, dst int64) {
	ka, kb := kind[ia], kind[ib]
	if ka == 0 || kb == 0 {
		kind[dst] = 0
		alen[dst] = 0
		return
	}
	aoA, aoB, aoD := ia*64, ib*64, dst*64
	if ka == 1 && kb == 1 {
		la, lb := alen[ia], alen[ib]
		var i, j, n int64 = 0, 0, 0
		for i < la && j < lb {
			va, vb := arr[aoA+i], arr[aoB+j]
			if va < vb {
				i += 1
			} else if va > vb {
				j += 1
			} else {
				arr[aoD+n] = va
				n += 1
				i += 1
				j += 1
			}
		}
		if n == 0 {
			kind[dst] = 0
		} else {
			kind[dst] = 1
		}
		alen[dst] = n
		return
	}
	if ka == 1 && kb == 2 {
		la := alen[ia]
		var i, n int64 = 0, 0
		for i < la {
			v := arr[aoA+i]
			if (bpool[aoB+(v>>6)]>>uint(v&63))&1 != 0 {
				arr[aoD+n] = v
				n += 1
			}
			i += 1
		}
		if n == 0 {
			kind[dst] = 0
		} else {
			kind[dst] = 1
		}
		alen[dst] = n
		return
	}
	if ka == 2 && kb == 1 {
		lb := alen[ib]
		var j, n int64 = 0, 0
		for j < lb {
			v := arr[aoB+j]
			if (bpool[aoA+(v>>6)]>>uint(v&63))&1 != 0 {
				arr[aoD+n] = v
				n += 1
			}
			j += 1
		}
		if n == 0 {
			kind[dst] = 0
		} else {
			kind[dst] = 1
		}
		alen[dst] = n
		return
	}
	var card, w int64 = 0, 0
	for w < words {
		val := bpool[aoA+w] & bpool[aoB+w]
		bpool[aoD+w] = val
		card += int64(bits.OnesCount64(val))
		w += 1
	}
	if card == 0 {
		kind[dst] = 0
		alen[dst] = 0
	} else if card <= arrayMax {
		kind[dst] = 1
		alen[dst] = bitsToArray(bpool, aoD, arr, aoD)
	} else {
		kind[dst] = 2
		alen[dst] = card
	}
}

func cOr(kind, alen, arr []int64, bpool []uint64, ia, ib, dst int64, tmp []int64) {
	ka, kb := kind[ia], kind[ib]
	if ka == 0 {
		cCopy(kind, alen, arr, bpool, ib, dst)
		return
	}
	if kb == 0 {
		cCopy(kind, alen, arr, bpool, ia, dst)
		return
	}
	aoA, aoB, aoD := ia*64, ib*64, dst*64
	if ka == 1 && kb == 1 {
		la, lb := alen[ia], alen[ib]
		var i, j, n int64 = 0, 0, 0
		for i < la && j < lb {
			va, vb := arr[aoA+i], arr[aoB+j]
			if va < vb {
				tmp[n] = va
				n += 1
				i += 1
			} else if va > vb {
				tmp[n] = vb
				n += 1
				j += 1
			} else {
				tmp[n] = va
				n += 1
				i += 1
				j += 1
			}
		}
		for i < la {
			tmp[n] = arr[aoA+i]
			n += 1
			i += 1
		}
		for j < lb {
			tmp[n] = arr[aoB+j]
			n += 1
			j += 1
		}
		if n <= arrayMax {
			kind[dst] = 1
			alen[dst] = n
			var t int64 = 0
			for t < n {
				arr[aoD+t] = tmp[t]
				t += 1
			}
		} else {
			kind[dst] = 2
			alen[dst] = n
			var w int64 = 0
			for w < words {
				bpool[aoD+w] = 0
				w += 1
			}
			var t int64 = 0
			for t < n {
				v := tmp[t]
				bpool[aoD+(v>>6)] |= uint64(1) << uint(v&63)
				t += 1
			}
		}
		return
	}
	if ka == 1 && kb == 2 {
		var w int64 = 0
		for w < words {
			bpool[aoD+w] = bpool[aoB+w]
			w += 1
		}
		la := alen[ia]
		var i int64 = 0
		for i < la {
			v := arr[aoA+i]
			bpool[aoD+(v>>6)] |= uint64(1) << uint(v&63)
			i += 1
		}
		var card int64 = 0
		w = 0
		for w < words {
			card += int64(bits.OnesCount64(bpool[aoD+w]))
			w += 1
		}
		kind[dst] = 2
		alen[dst] = card
		return
	}
	if ka == 2 && kb == 1 {
		var w int64 = 0
		for w < words {
			bpool[aoD+w] = bpool[aoA+w]
			w += 1
		}
		lb := alen[ib]
		var j int64 = 0
		for j < lb {
			v := arr[aoB+j]
			bpool[aoD+(v>>6)] |= uint64(1) << uint(v&63)
			j += 1
		}
		var card int64 = 0
		w = 0
		for w < words {
			card += int64(bits.OnesCount64(bpool[aoD+w]))
			w += 1
		}
		kind[dst] = 2
		alen[dst] = card
		return
	}
	var card, w int64 = 0, 0
	for w < words {
		val := bpool[aoA+w] | bpool[aoB+w]
		bpool[aoD+w] = val
		card += int64(bits.OnesCount64(val))
		w += 1
	}
	kind[dst] = 2
	alen[dst] = card
}

func cAndNot(kind, alen, arr []int64, bpool []uint64, ia, ib, dst int64) {
	ka, kb := kind[ia], kind[ib]
	if ka == 0 {
		kind[dst] = 0
		alen[dst] = 0
		return
	}
	if kb == 0 {
		cCopy(kind, alen, arr, bpool, ia, dst)
		return
	}
	aoA, aoB, aoD := ia*64, ib*64, dst*64
	if ka == 1 && kb == 1 {
		la, lb := alen[ia], alen[ib]
		var i, j, n int64 = 0, 0, 0
		for i < la && j < lb {
			va, vb := arr[aoA+i], arr[aoB+j]
			if va < vb {
				arr[aoD+n] = va
				n += 1
				i += 1
			} else if va > vb {
				j += 1
			} else {
				i += 1
				j += 1
			}
		}
		for i < la {
			arr[aoD+n] = arr[aoA+i]
			n += 1
			i += 1
		}
		if n == 0 {
			kind[dst] = 0
		} else {
			kind[dst] = 1
		}
		alen[dst] = n
		return
	}
	if ka == 1 && kb == 2 {
		la := alen[ia]
		var i, n int64 = 0, 0
		for i < la {
			v := arr[aoA+i]
			if (bpool[aoB+(v>>6)]>>uint(v&63))&1 == 0 {
				arr[aoD+n] = v
				n += 1
			}
			i += 1
		}
		if n == 0 {
			kind[dst] = 0
		} else {
			kind[dst] = 1
		}
		alen[dst] = n
		return
	}
	var card int64 = 0
	if ka == 2 && kb == 1 {
		var w int64 = 0
		for w < words {
			bpool[aoD+w] = bpool[aoA+w]
			w += 1
		}
		lb := alen[ib]
		var j int64 = 0
		for j < lb {
			v := arr[aoB+j]
			bpool[aoD+(v>>6)] &^= uint64(1) << uint(v&63)
			j += 1
		}
		w = 0
		for w < words {
			card += int64(bits.OnesCount64(bpool[aoD+w]))
			w += 1
		}
	} else {
		var w int64 = 0
		for w < words {
			val := bpool[aoA+w] &^ bpool[aoB+w]
			bpool[aoD+w] = val
			card += int64(bits.OnesCount64(val))
			w += 1
		}
	}
	if card == 0 {
		kind[dst] = 0
		alen[dst] = 0
	} else if card <= arrayMax {
		kind[dst] = 1
		alen[dst] = bitsToArray(bpool, aoD, arr, aoD)
	} else {
		kind[dst] = 2
		alen[dst] = card
	}
}

func cXor(kind, alen, arr []int64, bpool []uint64, ia, ib, dst int64, tmp []int64) {
	ka, kb := kind[ia], kind[ib]
	if ka == 0 {
		cCopy(kind, alen, arr, bpool, ib, dst)
		return
	}
	if kb == 0 {
		cCopy(kind, alen, arr, bpool, ia, dst)
		return
	}
	aoA, aoB, aoD := ia*64, ib*64, dst*64
	if ka == 1 && kb == 1 {
		la, lb := alen[ia], alen[ib]
		var i, j, n int64 = 0, 0, 0
		for i < la && j < lb {
			va, vb := arr[aoA+i], arr[aoB+j]
			if va < vb {
				tmp[n] = va
				n += 1
				i += 1
			} else if va > vb {
				tmp[n] = vb
				n += 1
				j += 1
			} else {
				i += 1
				j += 1
			}
		}
		for i < la {
			tmp[n] = arr[aoA+i]
			n += 1
			i += 1
		}
		for j < lb {
			tmp[n] = arr[aoB+j]
			n += 1
			j += 1
		}
		if n == 0 {
			kind[dst] = 0
			alen[dst] = 0
		} else if n <= arrayMax {
			kind[dst] = 1
			alen[dst] = n
			var t int64 = 0
			for t < n {
				arr[aoD+t] = tmp[t]
				t += 1
			}
		} else {
			kind[dst] = 2
			alen[dst] = n
			var w int64 = 0
			for w < words {
				bpool[aoD+w] = 0
				w += 1
			}
			var t int64 = 0
			for t < n {
				v := tmp[t]
				bpool[aoD+(v>>6)] |= uint64(1) << uint(v&63)
				t += 1
			}
		}
		return
	}
	if ka == 1 && kb == 2 {
		var w int64 = 0
		for w < words {
			bpool[aoD+w] = bpool[aoB+w]
			w += 1
		}
		la := alen[ia]
		var i int64 = 0
		for i < la {
			v := arr[aoA+i]
			bpool[aoD+(v>>6)] ^= uint64(1) << uint(v&63)
			i += 1
		}
	} else if ka == 2 && kb == 1 {
		var w int64 = 0
		for w < words {
			bpool[aoD+w] = bpool[aoA+w]
			w += 1
		}
		lb := alen[ib]
		var j int64 = 0
		for j < lb {
			v := arr[aoB+j]
			bpool[aoD+(v>>6)] ^= uint64(1) << uint(v&63)
			j += 1
		}
	} else {
		var w int64 = 0
		for w < words {
			bpool[aoD+w] = bpool[aoA+w] ^ bpool[aoB+w]
			w += 1
		}
	}
	var card, w int64 = 0, 0
	for w < words {
		card += int64(bits.OnesCount64(bpool[aoD+w]))
		w += 1
	}
	if card == 0 {
		kind[dst] = 0
		alen[dst] = 0
	} else if card <= arrayMax {
		kind[dst] = 1
		alen[dst] = bitsToArray(bpool, aoD, arr, aoD)
	} else {
		kind[dst] = 2
		alen[dst] = card
	}
}

func cRank(kind, alen, arr []int64, bpool []uint64, idx, limit int64) int64 {
	k := kind[idx]
	if k == 0 {
		return 0
	}
	off := idx * 64
	if k == 1 {
		var lo int64 = 0
		hi := alen[idx]
		for lo < hi {
			mid := (lo + hi) >> 1
			if arr[off+mid] <= limit {
				lo = mid + 1
			} else {
				hi = mid
			}
		}
		return lo
	}
	fullW := limit >> 6
	rem := limit & 63
	var r, w int64 = 0, 0
	for w < fullW {
		r += int64(bits.OnesCount64(bpool[off+w]))
		w += 1
	}
	var mask uint64 = ^uint64(0)
	if rem < 63 {
		mask = (uint64(1) << uint(rem+1)) - 1
	}
	r += int64(bits.OnesCount64(bpool[off+fullW] & mask))
	return r
}

func main() {
	nSlots := nMaps*nChunks + 2
	res1 := nMaps * nChunks
	res2 := res1 + 1

	kind := make([]int64, nSlots)
	alen := make([]int64, nSlots)
	arr := make([]int64, nSlots*64)
	bpool := make([]uint64, nSlots*64)
	tmp := make([]int64, 128)

	var rng int64 = 76543219
	var bi int64 = 0
	for bi < nMaps {
		var c int64 = 0
		for c < nChunks {
			slot := bi*nChunks + c
			soff := slot * 64
			rng = (rng*1103515245 + 12345) & 2147483647
			mode := (bi + c + (rng >> 12)) % 5
			if mode == 0 {
				kind[slot] = 0
				alen[slot] = 0
			} else if mode == 1 || mode == 2 {
				cnt := 12 + ((rng >> 4) % 45)
				var k int64 = 0
				for k < cnt {
					rng = (rng*1103515245 + 12345) & 2147483647
					v := (rng >> 8) & 4095
					bpool[soff+(v>>6)] |= uint64(1) << uint(v&63)
					k += 1
				}
				kind[slot] = 1
				alen[slot] = bitsToArray(bpool, soff, arr, soff)
			} else {
				cnt := 180 + ((rng >> 4) % 1020)
				var card, k int64 = 0, 0
				for k < cnt {
					rng = (rng*1103515245 + 12345) & 2147483647
					v := (rng >> 8) & 4095
					w := v >> 6
					m := uint64(1) << uint(v&63)
					if (bpool[soff+w] & m) == 0 {
						bpool[soff+w] |= m
						card += 1
					}
					k += 1
				}
				if card <= arrayMax {
					kind[slot] = 1
					alen[slot] = bitsToArray(bpool, soff, arr, soff)
				} else {
					kind[slot] = 2
					alen[slot] = card
				}
			}
			c += 1
		}
		bi += 1
	}

	var totalCard, ck, q int64 = 0, 0, 0
	for q < 600 {
		a := (q*7 + 3) % nMaps
		b := (q*13 + 11) % nMaps
		cIdx := (q*19 + 5) % nMaps
		op := q & 3
		limitVal := (q*4093 + 127) & 4095
		var qCard, qRank, qKinds, ch int64 = 0, 0, 0, 0
		for ch < nChunks {
			sa := a*nChunks + ch
			sb := b*nChunks + ch
			if op == 0 {
				cAnd(kind, alen, arr, bpool, sa, sb, res1)
			} else if op == 1 {
				cOr(kind, alen, arr, bpool, sa, sb, res1, tmp)
			} else if op == 2 {
				cAndNot(kind, alen, arr, bpool, sa, sb, res1)
			} else {
				cXor(kind, alen, arr, bpool, sa, sb, res1, tmp)
			}
			outSlot := res1
			if (q & 1) == 0 {
				sc := cIdx*nChunks + ch
				cAnd(kind, alen, arr, bpool, res1, sc, res2)
				outSlot = res2
			}
			qCard += alen[outSlot]
			qRank += cRank(kind, alen, arr, bpool, outSlot, limitVal)
			qKinds = (qKinds*3 + kind[outSlot]) % 997
			ch += 1
		}
		totalCard += qCard
		ck = (ck*31 + qCard*17 + qRank*7 + qKinds) % modV
		q += 1
	}

	fmt.Printf("%d\n%d\n", totalCard, ck)
}
