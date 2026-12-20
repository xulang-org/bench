package main

import (
	"fmt"
	"os"
)

func main() {
	limit := 50000000
	argc := len(os.Args)
	if argc > 1000 {
		limit -= argc
	}
	s := 0
	i := 0
	for i < limit {
		s += i & 1023
		i += 1
	}
	fmt.Println(s)
}
