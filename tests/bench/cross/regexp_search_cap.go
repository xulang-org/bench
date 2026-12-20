package main

import (
	"fmt"
	"regexp"
	"strconv"
	"strings"
)

func pushPad2(b *strings.Builder, n int) {
	if n < 10 {
		b.WriteByte('0')
	}
	b.WriteString(strconv.Itoa(n))
}

func pushPad4(b *strings.Builder, n int) {
	if n < 10 {
		b.WriteString("000")
	} else if n < 100 {
		b.WriteString("00")
	} else if n < 1000 {
		b.WriteByte('0')
	}
	b.WriteString(strconv.Itoa(n))
}

func buildTextB(rows int) string {
	methods := [4]string{"GET", "POST", "PUT", "DELETE"}
	var b strings.Builder
	i := 0
	for i < rows {
		b.WriteString("2026-12-01T12:00:")
		pushPad2(&b, i%60)
		r9 := i % 9
		if i%90 == 15 {
			b.WriteString("Z WARN worker=")
			b.WriteString(strconv.Itoa(i))
			b.WriteString(" msg=ERROR_TIMEOUT elapsed=5000ms status=504\n")
		} else if i%18 == 3 {
			b.WriteString("Z ERR worker=")
			b.WriteString(strconv.Itoa(i))
			b.WriteString(" code=ERROR_CONN:")
			b.WriteString(strconv.Itoa(1000 + i))
			b.WriteString(" host=srv")
			b.WriteString(strconv.Itoa(i % 7))
			b.WriteByte('\n')
		} else if r9 == 1 || r9 == 2 || r9 == 4 || r9 == 7 {
			b.WriteString("Z INFO method=")
			b.WriteString(methods[i%4])
			b.WriteString(" path=/api/v1/items/")
			b.WriteString(strconv.Itoa(i))
			b.WriteString(" ok latency=12ms\n")
		} else {
			b.WriteString("Z DBG heartbeat tick=")
			b.WriteString(strconv.Itoa(i))
			b.WriteString(" pool=default queue_depth=")
			b.WriteString(strconv.Itoa(i % 16))
			b.WriteByte('\n')
		}
		i++
	}
	return b.String()
}

func buildTextC() string {
	var b strings.Builder
	i := 0
	for i < 200 {
		b.WriteString("TS=2026-12-")
		pushPad2(&b, (i%28)+1)
		b.WriteByte(' ')
		pushPad2(&b, i%24)
		b.WriteByte(':')
		pushPad2(&b, (i*3)%60)
		b.WriteByte(':')
		pushPad2(&b, (i*7)%60)
		b.WriteString(" TOK=abcdefgh")
		b.WriteString(strconv.Itoa(1000 + i))
		b.WriteString(" ID=")
		b.WriteString(strconv.Itoa(i % 97))
		b.WriteByte('\n')
		i++
	}
	i = 0
	for i < 400 {
		b.WriteString("PAD_ROW_")
		pushPad4(&b, i)
		b.WriteString(" CPU=")
		b.WriteString(strconv.Itoa(i % 100))
		b.WriteString("% MEM=")
		b.WriteString(strconv.Itoa(128 + (i % 512)))
		b.WriteString("MB OK\n")
		i++
	}
	return b.String()
}

func buildTextD() string {
	chunk := "log: foo_ERROR item=12 bar_error MIX_Error; 中文测试正则表达式 性能基准与正确性验证;\n"
	var b strings.Builder
	i := 0
	for i < 65 {
		b.WriteString(chunk)
		i++
	}
	return b.String()
}

func main() {
	reLit := regexp.MustCompile(`ERROR_TIMEOUT`)
	rePfx := regexp.MustCompile(`ERROR_[A-Z]+:[0-9]+`)
	reAlt := regexp.MustCompile(`GET|POST|PUT|DELETE`)
	reTS := regexp.MustCompile(`([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2})`)
	reAmb := regexp.MustCompile(`([a-z]+)([a-z]+[0-9]+)`)
	reHan := regexp.MustCompile(`\p{Han}+`)
	reIcase := regexp.MustCompile(`(?i)[a-z]+_error`)

	textB := buildTextB(1800)
	textC := buildTextC()
	textD := buildTextD()

	var matchCount int64
	var byteSum int64

	var i int64
	for i < 150 {
		idx := reLit.FindAllStringIndex(textB, -1)
		matchCount += int64(len(idx))
		k := 0
		for k < len(idx) {
			byteSum += int64(idx[k][1] - idx[k][0])
			k++
		}
		i++
	}

	i = 0
	for i < 150 {
		idx := rePfx.FindAllStringIndex(textB, -1)
		matchCount += int64(len(idx))
		k := 0
		for k < len(idx) {
			byteSum += int64(idx[k][1] - idx[k][0])
			k++
		}
		i++
	}

	i = 0
	for i < 80 {
		idx := reAlt.FindAllStringIndex(textB, -1)
		matchCount += int64(len(idx))
		k := 0
		for k < len(idx) {
			byteSum += int64(idx[k][1] - idx[k][0])
			k++
		}
		i++
	}

	i = 0
	for i < 80 {
		rows := reTS.FindAllStringSubmatch(textC, -1)
		matchCount += int64(len(rows))
		r := 0
		for r < len(rows) {
			row := rows[r]
			k := 0
			for k < len(row) {
				byteSum += int64(len(row[k]))
				k++
			}
			r++
		}
		i++
	}

	i = 0
	for i < 80 {
		rows := reAmb.FindAllStringSubmatch(textC, -1)
		matchCount += int64(len(rows))
		r := 0
		for r < len(rows) {
			row := rows[r]
			k := 0
			for k < len(row) {
				byteSum += int64(len(row[k]))
				k++
			}
			r++
		}
		i++
	}

	i = 0
	for i < 80 {
		idx := reHan.FindAllStringIndex(textD, -1)
		matchCount += int64(len(idx))
		k := 0
		for k < len(idx) {
			byteSum += int64(idx[k][1] - idx[k][0])
			k++
		}
		i++
	}

	i = 0
	for i < 80 {
		idx := reIcase.FindAllStringIndex(textD, -1)
		matchCount += int64(len(idx))
		k := 0
		for k < len(idx) {
			byteSum += int64(idx[k][1] - idx[k][0])
			k++
		}
		i++
	}

	fmt.Println(matchCount)
	fmt.Println(byteSum)
}
