// Package vpatch: small binary diff format for VHRAccess (data.win patch).
// File: "VHRP1" | sha256(old) | sha256(new) | uint64 newSize | zlib(ops)
// ops: 1 = copy with byte-diff: int64 oldOff, uint32 len, len diff bytes (new-old)
//      2 = literal: uint32 len, len bytes
package vpatch

import (
	"bytes"
	"compress/zlib"
	"crypto/sha256"
	"encoding/binary"
	"errors"
	"index/suffixarray"
	"io"
)

const magic = "VHRP1"

type Header struct {
	Old, New [32]byte
	Size     uint64
}

func Diff(old, nw []byte) []byte {
	sa := suffixarray.New(old)
	var ops bytes.Buffer
	var lit []byte
	flushLit := func() {
		if len(lit) == 0 {
			return
		}
		ops.WriteByte(2)
		binary.Write(&ops, binary.LittleEndian, uint32(len(lit)))
		ops.Write(lit)
		lit = lit[:0]
	}
	const key = 24
	p := 0
	lastOld := 0
	for p < len(nw) {
		bestOff, bestLen := -1, 0
		if p+key <= len(nw) {
			// try continuing at the expected old position first (shifted data)
			cands := []int{}
			if lastOld+key <= len(old) {
				cands = append(cands, lastOld)
			}
			cands = append(cands, sa.Lookup(nw[p:p+key], 16)...)
			for _, q := range cands {
				n := 0
				for q+n < len(old) && p+n < len(nw) && old[q+n] == nw[p+n] {
					n++
				}
				if n > bestLen {
					bestLen, bestOff = n, q
				}
			}
		}
		if bestLen < key {
			lit = append(lit, nw[p])
			p++
			continue
		}
		// approximate extension: keep going while at least 3/4 of the last 32 bytes match
		n := bestLen
		window := make([]bool, 32)
		matches := 32
		for i := range window {
			window[i] = true
		}
		for bestOff+n < len(old) && p+n < len(nw) {
			m := old[bestOff+n] == nw[p+n]
			w := n % 32
			if window[w] {
				matches--
			}
			window[w] = m
			if m {
				matches++
			}
			if matches < 24 {
				break
			}
			n++
		}
		// trim trailing mismatches
		for n > bestLen && old[bestOff+n-1] != nw[p+n-1] {
			n--
		}
		flushLit()
		ops.WriteByte(1)
		binary.Write(&ops, binary.LittleEndian, int64(bestOff))
		binary.Write(&ops, binary.LittleEndian, uint32(n))
		d := make([]byte, n)
		for i := 0; i < n; i++ {
			d[i] = nw[p+i] - old[bestOff+i]
		}
		ops.Write(d)
		p += n
		lastOld = bestOff + n
	}
	flushLit()
	var out bytes.Buffer
	out.WriteString(magic)
	ho, hn := sha256.Sum256(old), sha256.Sum256(nw)
	out.Write(ho[:])
	out.Write(hn[:])
	binary.Write(&out, binary.LittleEndian, uint64(len(nw)))
	zw, _ := zlib.NewWriterLevel(&out, zlib.BestCompression)
	zw.Write(ops.Bytes())
	zw.Close()
	return out.Bytes()
}

func ReadHeader(patch []byte) (Header, error) {
	var h Header
	if len(patch) < 5+64+8 || string(patch[:5]) != magic {
		return h, errors.New("not a valid patch file")
	}
	copy(h.Old[:], patch[5:37])
	copy(h.New[:], patch[37:69])
	h.Size = binary.LittleEndian.Uint64(patch[69:77])
	return h, nil
}

func Apply(old, patch []byte) ([]byte, error) {
	h, err := ReadHeader(patch)
	if err != nil {
		return nil, err
	}
	if sha256.Sum256(old) != h.Old {
		return nil, errors.New("the source file does not match the patch")
	}
	zr, err := zlib.NewReader(bytes.NewReader(patch[77:]))
	if err != nil {
		return nil, err
	}
	ops, err := io.ReadAll(zr)
	if err != nil {
		return nil, err
	}
	out := make([]byte, 0, h.Size)
	r := bytes.NewReader(ops)
	for {
		t, err := r.ReadByte()
		if err == io.EOF {
			break
		}
		switch t {
		case 1:
			var off int64
			var n uint32
			binary.Read(r, binary.LittleEndian, &off)
			binary.Read(r, binary.LittleEndian, &n)
			if off < 0 || off+int64(n) > int64(len(old)) {
				return nil, errors.New("patch file is damaged")
			}
			d := make([]byte, n)
			if _, err := io.ReadFull(r, d); err != nil {
				return nil, err
			}
			for i := uint32(0); i < n; i++ {
				out = append(out, old[off+int64(i)]+d[i])
			}
		case 2:
			var n uint32
			binary.Read(r, binary.LittleEndian, &n)
			d := make([]byte, n)
			if _, err := io.ReadFull(r, d); err != nil {
				return nil, err
			}
			out = append(out, d...)
		default:
			return nil, errors.New("patch file is damaged")
		}
	}
	if uint64(len(out)) != h.Size || sha256.Sum256(out) != h.New {
		return nil, errors.New("result does not match (checksum)")
	}
	return out, nil
}
