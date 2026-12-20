package main

import (
	"fmt"
	"os"
)

type Acc struct {
	n int
}

func (a *Acc) add(x int) {
	a.n += x
}

func main() {
	limit := 8000000
	argc := len(os.Args)
	if argc > 1000 {
		limit -= argc
	}
	a := Acc{n: 0}
	i := 0
	for i < limit {
		a.add(i & 7)
		i += 1
	}
	fmt.Println(a.n)
}
