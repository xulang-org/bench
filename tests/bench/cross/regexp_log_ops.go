package main

import (
	"fmt"
	"regexp"
	"strconv"
	"strings"
)

func buildText(rows int) string {
	var b strings.Builder
	i := 0
	for i < rows {
		id := strconv.Itoa(i + 100)
		maj := strconv.Itoa((i % 9) + 1)
		mn := strconv.Itoa((i*7 + 3) % 99)
		b.WriteString("node_id=")
		b.WriteString(id)
		b.WriteString(", region=us_east_")
		b.WriteString(maj)
		b.WriteString("; ver=")
		b.WriteString(maj)
		b.WriteString(".")
		b.WriteString(mn)
		b.WriteString(" | tags=alpha,beta,gamma\n")
		i++
	}
	return b.String()
}

func main() {
	reKV := regexp.MustCompile(`[a-zA-Z_][a-zA-Z0-9_]*=[0-9]+`)
	reSep := regexp.MustCompile("[,;| \n]+")
	reVer := regexp.MustCompile(`([0-9]+)\.([0-9]+)`)

	text := buildText(36)
	var count int64
	var checksum int64
	var i int64
	for i < 1200 {
		matches := reKV.FindAllString(text, -1)
		count += int64(len(matches))
		checksum += int64(len(matches))
		if len(matches) > 0 {
			checksum += int64(len(matches[0]) + len(matches[len(matches)-1]))
		}

		parts := reSep.Split(text, -1)
		count += int64(len(parts))
		checksum += int64(len(parts))
		if len(parts) > 0 {
			checksum += int64(len(parts[0]))
		}

		r1 := reVer.ReplaceAllString(text, "v$1:$2")
		r2 := reKV.ReplaceAllString(r1, "KEY=0")
		checksum += int64(len(r1) + len(r2))
		if len(r2) > 0 {
			checksum += int64(r2[0]) + int64(r2[len(r2)-1])
		}
		i++
	}
	fmt.Println(count)
	fmt.Println(checksum)
}
