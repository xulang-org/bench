package main

import "fmt"

const modV int64 = 1000000007

func worker(jobCh chan int64, resCh chan int64) {
	const nSt = 128
	const rows = 49152
	var stMin, stMax, stSum, stCnt [nSt]int64
	var line [16]byte

	for {
		tid := <-jobCh
		if tid < 0 {
			return
		}
		for s := 0; s < nSt; s++ {
			stMin[s] = 99999
			stMax[s] = -99999
			stSum[s] = 0
			stCnt[s] = 0
		}
		rng := (tid+1)*1000003 + 77777
		for r := 0; r < rows; r++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			sid := (rng >> 8) & 127
			rng = (rng*1103515245 + 12345) & 2147483647
			tVal := (rng % 999) - 499

			line[0] = 'S'
			line[1] = byte('0' + sid/100)
			line[2] = byte('0' + (sid/10)%10)
			line[3] = byte('0' + sid%10)
			line[4] = ';'
			slen := 5
			tv := tVal
			if tv < 0 {
				line[slen] = '-'
				slen++
				tv = -tv
			}
			whole, frac := tv/10, tv%10
			if whole >= 10 {
				line[slen] = byte('0' + whole/10)
				slen++
			}
			line[slen] = byte('0' + whole%10)
			line[slen+1] = '.'
			line[slen+2] = byte('0' + frac)
			line[slen+3] = '\n'

			pos := 1
			psid := 0
			for line[pos] != ';' {
				psid = psid*10 + int(line[pos]-'0')
				pos++
			}
			pos++
			neg := false
			if line[pos] == '-' {
				neg = true
				pos++
			}
			var ptemp int64
			for line[pos] != '\n' {
				b := line[pos]
				if b != '.' {
					ptemp = ptemp*10 + int64(b-'0')
				}
				pos++
			}
			if neg {
				ptemp = -ptemp
			}
			if ptemp < stMin[psid] {
				stMin[psid] = ptemp
			}
			if ptemp > stMax[psid] {
				stMax[psid] = ptemp
			}
			stSum[psid] += ptemp
			stCnt[psid]++
		}
		lh := tid + 1
		for s := 0; s < nSt; s++ {
			if stCnt[s] > 0 {
				mnM := ((stMin[s] % modV) + modV) % modV
				smM := ((stSum[s] % modV) + modV) % modV
				mxM := ((stMax[s] % modV) + modV) % modV
				lh = (lh*131 + mnM + smM*3 + mxM*7 + stCnt[s]*13) % modV
			}
		}
		resCh <- (lh*128 + tid)
	}
}

func main() {
	const nWorkers = 8
	const nChunks = 64

	jobChs := make([]chan int64, nWorkers)
	for w := 0; w < nWorkers; w++ {
		jobChs[w] = make(chan int64, 16)
	}
	resCh := make(chan int64, 64)
	for w := 0; w < nWorkers; w++ {
		go worker(jobChs[w], resCh)
	}
	for tid := int64(0); tid < nChunks; tid++ {
		jobChs[tid&7] <- tid
	}
	for w := 0; w < nWorkers; w++ {
		jobChs[w] <- -1
	}

	var slotHash [nChunks]int64
	for i := 0; i < nChunks; i++ {
		packed := <-resCh
		slotHash[packed&127] = packed >> 7
	}
	var ck int64
	for tid := 0; tid < nChunks; tid++ {
		ck = (ck*31 + slotHash[tid]) % modV
	}
	fmt.Printf("%d\n%d\n", int64(nChunks*49152), ck)
}
