package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const nPosts = 4000
	const nTags = 96

	zipfCDF := make([]int64, nTags)
	var wSum int64
	for t := 0; t < nTags; t++ {
		wSum += int64(100000 / (t + 4))
		zipfCDF[t] = wSum
	}

	postTagOff := make([]int, nPosts)
	postTagCnt := make([]int, nPosts)
	postTags := make([]int, 0, nPosts*6)
	tagDeg := make([]int, nTags)

	var rng int64 = 44882211
	for p := 0; p < nPosts; p++ {
		offP := len(postTags)
		postTagOff[p] = offP
		rng = (rng*1103515245 + 12345) & 2147483647
		nt := 3 + int(rng%4)
		added := 0
		for added < nt {
			rng = (rng*1103515245 + 12345) & 2147483647
			rval := rng % wSum
			lo, hi := 0, nTags-1
			for lo < hi {
				mid := (lo + hi) / 2
				if zipfCDF[mid] <= rval {
					lo = mid + 1
				} else {
					hi = mid
				}
			}
			dup := false
			for k := 0; k < added; k++ {
				if postTags[offP+k] == lo {
					dup = true
					break
				}
			}
			if !dup {
				postTags = append(postTags, lo)
				tagDeg[lo]++
				added++
			}
		}
		postTagCnt[p] = added
	}

	tagHead := make([]int, nTags+1)
	acc := 0
	for t := 0; t < nTags; t++ {
		tagHead[t] = acc
		acc += tagDeg[t]
	}
	tagHead[nTags] = acc

	tagPosts := make([]int, acc)
	tagCur := make([]int, nTags)
	copy(tagCur, tagHead[:nTags])
	for p := 0; p < nPosts; p++ {
		offP, cntP := postTagOff[p], postTagCnt[p]
		for k := 0; k < cntP; k++ {
			tg := postTags[offP+k]
			tagPosts[tagCur[tg]] = p
			tagCur[tg]++
		}
	}

	counts := make([]int64, nPosts)
	seen := make([]int, nPosts)
	touched := make([]int, nPosts)
	for i := range seen {
		seen[i] = -1
	}

	var totalPairs, ck int64
	for p := 0; p < nPosts; p++ {
		offP, cntP := postTagOff[p], postTagCnt[p]
		nTouched := 0
		for k := 0; k < cntP; k++ {
			tg := postTags[offP+k]
			for j := tagHead[tg]; j < tagHead[tg+1]; j++ {
				q := tagPosts[j]
				if q != p {
					if seen[q] != p {
						seen[q] = p
						counts[q] = 1
						touched[nTouched] = q
						nTouched++
					} else {
						counts[q]++
					}
				}
			}
		}
		topID := [5]int{-1, -1, -1, -1, -1}
		var topS [5]int64
		for ti := 0; ti < nTouched; ti++ {
			q := touched[ti]
			key := counts[q]*100000 + int64(50000-q)
			if key > topS[0] {
				topS[4], topID[4] = topS[3], topID[3]
				topS[3], topID[3] = topS[2], topID[2]
				topS[2], topID[2] = topS[1], topID[1]
				topS[1], topID[1] = topS[0], topID[0]
				topS[0], topID[0] = key, q
			} else if key > topS[1] {
				topS[4], topID[4] = topS[3], topID[3]
				topS[3], topID[3] = topS[2], topID[2]
				topS[2], topID[2] = topS[1], topID[1]
				topS[1], topID[1] = key, q
			} else if key > topS[2] {
				topS[4], topID[4] = topS[3], topID[3]
				topS[3], topID[3] = topS[2], topID[2]
				topS[2], topID[2] = key, q
			} else if key > topS[3] {
				topS[4], topID[4] = topS[3], topID[3]
				topS[3], topID[3] = key, q
			} else if key > topS[4] {
				topS[4], topID[4] = key, q
			}
		}
		var h int64
		mults := [5]int64{1, 3, 5, 7, 11}
		for i := 0; i < 5; i++ {
			if topID[i] != -1 {
				totalPairs++
				h += int64(topID[i]+1) * counts[topID[i]] * mults[i]
			}
		}
		ck = (ck*31 + h) % modV
	}
	fmt.Println(totalPairs)
	fmt.Println(ck)
}
