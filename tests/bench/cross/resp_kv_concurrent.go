package main

import "fmt"

const modV int64 = 1000000007

func appendIntBytes(buf []byte, pos int, val int64) int {
	p, v := pos, val
	if v == 0 {
		buf[p] = '0'
		return p + 1
	}
	if v < 0 {
		buf[p] = '-'
		p++
		v = -v
	}
	div := int64(1)
	for v/div >= 10 {
		div *= 10
	}
	for div > 0 {
		buf[p] = byte('0' + (v / div))
		p++
		v %= div
		div /= 10
	}
	return p
}

func worker(jobCh chan int64, resCh chan int64) {
	const nCmds = 20480
	const htCap = 1024
	var htState [htCap]int8
	var htKey, htVal [htCap]int64
	var cmdBuf, respBuf [64]byte

	for {
		tid := <-jobCh
		if tid < 0 {
			return
		}
		for i := 0; i < htCap; i++ {
			htState[i], htKey[i], htVal[i] = 0, 0, 0
		}
		rng := (tid+1)*1000003 + 314159
		lh := tid + 1
		for ci := 0; ci < nCmds; ci++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			op := (rng >> 8) & 3
			rng = (rng*1103515245 + 12345) & 2147483647
			kid := (rng >> 8) & 511
			rng = (rng*1103515245 + 12345) & 2147483647
			val := (rng >> 8) % 100000

			cp := 0
			cmdBuf[cp] = '*'
			if op == 0 {
				cmdBuf[cp+1] = '3'
			} else {
				cmdBuf[cp+1] = '2'
			}
			cmdBuf[cp+2], cmdBuf[cp+3] = '\r', '\n'
			cp += 4
			if op == 0 {
				copy(cmdBuf[cp:], "$3\r\nSET\r\n"); cp += 9
			} else if op == 1 {
				copy(cmdBuf[cp:], "$3\r\nGET\r\n"); cp += 9
			} else if op == 2 {
				copy(cmdBuf[cp:], "$4\r\nINCR\r\n"); cp += 10
			} else {
				copy(cmdBuf[cp:], "$3\r\nDEL\r\n"); cp += 9
			}
			cmdBuf[cp], cmdBuf[cp+1], cmdBuf[cp+2], cmdBuf[cp+3] = '$', '4', '\r', '\n'
			cmdBuf[cp+4] = 'K'
			cmdBuf[cp+5] = byte('0' + kid/100)
			cmdBuf[cp+6] = byte('0' + (kid/10)%10)
			cmdBuf[cp+7] = byte('0' + kid%10)
			cmdBuf[cp+8], cmdBuf[cp+9] = '\r', '\n'
			cp += 10
			if op == 0 {
				cmdBuf[cp], cmdBuf[cp+1], cmdBuf[cp+2], cmdBuf[cp+3] = '$', '5', '\r', '\n'
				cmdBuf[cp+4] = byte('0' + val/10000)
				cmdBuf[cp+5] = byte('0' + (val/1000)%10)
				cmdBuf[cp+6] = byte('0' + (val/100)%10)
				cmdBuf[cp+7] = byte('0' + (val/10)%10)
				cmdBuf[cp+8] = byte('0' + val%10)
				cmdBuf[cp+9], cmdBuf[cp+10] = '\r', '\n'
				cp += 11
			}

			p := 1
			argc := int(cmdBuf[p] - '0')
			p += 4
			cmdLen := int(cmdBuf[p] - '0')
			p += 3
			cmdC0 := cmdBuf[p]
			p += cmdLen + 3
			keyLen := int(cmdBuf[p] - '0')
			p += 3
			var kh int64 = 2166136261
			kEnd := p + keyLen
			for p < kEnd {
				kh = ((kh ^ int64(cmdBuf[p])) * 16777619) & 2147483647
				p++
			}
			p += 2
			var pval int64
			if argc == 3 {
				p++
				vlen := 0
				for cmdBuf[p] != '\r' {
					vlen = vlen*10 + int(cmdBuf[p]-'0')
					p++
				}
				p += 2
				vend := p + vlen
				for p < vend {
					pval = pval*10 + int64(cmdBuf[p]-'0')
					p++
				}
			}

			slot := int(kh & 1023)
			firstTomb, found := -1, -1
			for step := 0; step < htCap; step++ {
				st := htState[slot]
				if st == 0 {
					break
				} else if st == 2 {
					if firstTomb == -1 {
						firstTomb = slot
					}
				} else if htKey[slot] == kh {
					found = slot
					break
				}
				slot = (slot + 1) & 1023
			}

			rp := 0
			if cmdC0 == 'S' {
				dst := found
				if dst == -1 {
					if firstTomb != -1 { dst = firstTomb } else { dst = slot }
					htState[dst], htKey[dst] = 1, kh
				}
				htVal[dst] = pval
				copy(respBuf[:], "+OK\r\n"); rp = 5
			} else if cmdC0 == 'G' {
				if found == -1 {
					copy(respBuf[:], "$-1\r\n"); rp = 5
				} else {
					gv := htVal[found]
					respBuf[0] = '$'
					nd := int64(1)
					tmpV := gv
					if tmpV < 0 { tmpV = -tmpV }
					for tmpV >= 10 {
						nd++
						tmpV /= 10
					}
					lp := appendIntBytes(respBuf[:], 1, nd)
					respBuf[lp], respBuf[lp+1] = '\r', '\n'
					rp = appendIntBytes(respBuf[:], lp+2, gv)
					respBuf[rp], respBuf[rp+1] = '\r', '\n'
					rp += 2
				}
			} else if cmdC0 == 'I' {
				dst := found
				if dst == -1 {
					if firstTomb != -1 { dst = firstTomb } else { dst = slot }
					htState[dst], htKey[dst], htVal[dst] = 1, kh, 0
				}
				htVal[dst]++
				respBuf[0] = ':'
				rp = appendIntBytes(respBuf[:], 1, htVal[dst])
				respBuf[rp], respBuf[rp+1] = '\r', '\n'
				rp += 2
			} else {
				deleted := byte(0)
				if found != -1 {
					htState[found] = 2
					deleted = 1
				}
				respBuf[0], respBuf[1], respBuf[2], respBuf[3] = ':', '0'+deleted, '\r', '\n'
				rp = 4
			}

			rh := int64(rp)
			for bi := 0; bi < rp; bi++ {
				rh = (rh*37 + int64(respBuf[bi])) % modV
			}
			lh = (lh*131 + rh) % modV
		}
		resCh <- (lh*128 + tid)
	}
}

func main() {
	const nWorkers = 8
	const nBatches = 64

	jobChs := make([]chan int64, nWorkers)
	for w := 0; w < nWorkers; w++ {
		jobChs[w] = make(chan int64, 16)
	}
	resCh := make(chan int64, 64)
	for w := 0; w < nWorkers; w++ {
		go worker(jobChs[w], resCh)
	}
	for tid := int64(0); tid < nBatches; tid++ {
		jobChs[tid&7] <- tid
	}
	for w := 0; w < nWorkers; w++ {
		jobChs[w] <- -1
	}

	var slotHash [nBatches]int64
	for i := 0; i < nBatches; i++ {
		packed := <-resCh
		slotHash[packed&127] = packed >> 7
	}
	var ck int64
	for tid := 0; tid < nBatches; tid++ {
		ck = (ck*31 + slotHash[tid]) % modV
	}
	fmt.Printf("%d\n%d\n", int64(nBatches*20480), ck)
}
