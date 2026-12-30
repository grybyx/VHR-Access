// mkpatch old new out - creates a VHRAccess patch (build time, Linux)
package main

import (
	"fmt"
	"os"

	"vhraccess/patcher/vpatch"
)

func main() {
	if len(os.Args) != 4 {
		fmt.Println("mkpatch old new out")
		os.Exit(1)
	}
	old, err := os.ReadFile(os.Args[1])
	if err != nil {
		panic(err)
	}
	nw, err := os.ReadFile(os.Args[2])
	if err != nil {
		panic(err)
	}
	p := vpatch.Diff(old, nw)
	if err := os.WriteFile(os.Args[3], p, 0644); err != nil {
		panic(err)
	}
	back, err := vpatch.Apply(old, p)
	if err != nil || len(back) != len(nw) {
		fmt.Println("Selbsttest fehlgeschlagen:", err)
		os.Exit(2)
	}
	fmt.Printf("Patch %d Bytes, Selbsttest ok\n", len(p))
}
