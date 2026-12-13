package main

import (
	"fmt"
	"math/bits"
)

var b3IV = [8]uint32{
	0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
	0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
}

var msgPerm = [16]int{
	2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8,
}

func b3G(st *[16]uint32, a, b, c, d int, mx, my uint32) {
	st[a] = st[a] + st[b] + mx
	st[d] = bits.RotateLeft32(st[d]^st[a], -16)
	st[c] = st[c] + st[d]
	st[b] = bits.RotateLeft32(st[b]^st[c], -12)
	st[a] = st[a] + st[b] + my
	st[d] = bits.RotateLeft32(st[d]^st[a], -8)
	st[c] = st[c] + st[d]
	st[b] = bits.RotateLeft32(st[b]^st[c], -7)
}

func b3Compress(cv *[8]uint32, m *[16]uint32, counter uint64, blockLen, flags uint32, out *[8]uint32) {
	var st [16]uint32
	var mtmp [16]uint32
	i := 0
	for i < 8 {
		st[i] = cv[i]
		i += 1
	}
	st[8] = b3IV[0]
	st[9] = b3IV[1]
	st[10] = b3IV[2]
	st[11] = b3IV[3]
	st[12] = uint32(counter)
	st[13] = uint32(counter >> 32)
	st[14] = blockLen
	st[15] = flags

	r := 0
	for r < 7 {
		b3G(&st, 0, 4, 8, 12, m[0], m[1])
		b3G(&st, 1, 5, 9, 13, m[2], m[3])
		b3G(&st, 2, 6, 10, 14, m[4], m[5])
		b3G(&st, 3, 7, 11, 15, m[6], m[7])
		b3G(&st, 0, 5, 10, 15, m[8], m[9])
		b3G(&st, 1, 6, 11, 12, m[10], m[11])
		b3G(&st, 2, 7, 8, 13, m[12], m[13])
		b3G(&st, 3, 4, 9, 14, m[14], m[15])
		if r < 6 {
			k := 0
			for k < 16 {
				mtmp[k] = m[msgPerm[k]]
				k += 1
			}
			*m = mtmp
		}
		r += 1
	}
	i = 0
	for i < 8 {
		out[i] = st[i] ^ st[i+8]
		i += 1
	}
}

func main() {
	const bufLen int64 = 32768
	const nChunks int64 = bufLen / 1024
	const rounds int64 = 60
	buf := make([]byte, bufLen)
	var i int64 = 0
	for i < bufLen {
		buf[i] = byte((i*31 + 17) & 255)
		i += 1
	}

	lastCV := b3IV
	var cv [8]uint32
	var newCV [8]uint32
	var m [16]uint32
	var cvStack [64][8]uint32

	var totalChunks int64 = 0
	var r int64 = 0
	for r < rounds {
		k := 0
		for k < 8 {
			w := lastCV[k]
			pos := (r*997 + int64(k)*4099) % (bufLen - 4)
			buf[pos] ^= byte(w)
			buf[pos+1] ^= byte(w >> 8)
			buf[pos+2] ^= byte(w >> 16)
			buf[pos+3] ^= byte(w >> 24)
			k += 1
		}
		sp := 0
		var cidx int64 = 0
		for cidx < nChunks {
			cv = b3IV
			base := cidx * 1024
			blk := 0
			for blk < 16 {
				off := base + int64(blk)*64
				wi := 0
				for wi < 16 {
					bo := off + int64(wi)*4
					m[wi] = uint32(buf[bo]) | (uint32(buf[bo+1]) << 8) | (uint32(buf[bo+2]) << 16) | (uint32(buf[bo+3]) << 24)
					wi += 1
				}
				var fl uint32 = 0
				if blk == 0 {
					fl |= 1
				}
				if blk == 15 {
					fl |= 2
				}
				b3Compress(&cv, &m, uint64(cidx), 64, fl, &newCV)
				cv = newCV
				blk += 1
			}
			total := cidx + 1
			for (total&1) == 0 && sp > 0 {
				sp -= 1
				k = 0
				for k < 8 {
					m[k] = cvStack[sp][k]
					m[k+8] = cv[k]
					k += 1
				}
				var fl uint32 = 4
				if cidx == nChunks-1 && sp == 0 {
					fl |= 8
				}
				ivCopy := b3IV
				b3Compress(&ivCopy, &m, 0, 64, fl, &newCV)
				cv = newCV
				total >>= 1
			}
			cvStack[sp] = cv
			sp += 1
			cidx += 1
		}
		for sp > 1 {
			sp -= 1
			right := cvStack[sp]
			sp -= 1
			left := cvStack[sp]
			k = 0
			for k < 8 {
				m[k] = left[k]
				m[k+8] = right[k]
				k += 1
			}
			var fl uint32 = 4
			if sp == 0 {
				fl |= 8
			}
			ivCopy := b3IV
			b3Compress(&ivCopy, &m, 0, 64, fl, &newCV)
			cvStack[sp] = newCV
			sp += 1
		}
		lastCV = cvStack[0]
		totalChunks += nChunks
		r += 1
	}

	fmt.Printf("%d\n", totalChunks)
	w := 0
	for w < 8 {
		v := lastCV[w]
		fmt.Printf("%02x%02x%02x%02x", byte(v), byte(v>>8), byte(v>>16), byte(v>>24))
		w += 1
	}
	fmt.Println()
}
