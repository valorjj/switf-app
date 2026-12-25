// 아이콘과 매니페스트를 Go 링커가 읽는 .syso 파일로 만든다: go run ./windows/syso windows/rsrc_windows_amd64.syso
package main

import (
	"bytes"
	"encoding/binary"
	"image"
	"image/png"
	"os"

	resources "mongle/Resources"
	"mongle/windows/app"
)

const manifest = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
<trustInfo xmlns="urn:schemas-microsoft-com:asm.v3"><security><requestedPrivileges><requestedExecutionLevel level="asInvoker" uiAccess="false"/></requestedPrivileges></security></trustInfo>
<compatibility xmlns="urn:schemas-microsoft-com:compatibility.v1"><application><supportedOS Id="{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}"/></application></compatibility>
</assembly>`

type entry struct {
	kind, id int
	data     []byte
}

func main() {
	src, err := png.Decode(bytes.NewReader(resources.Icon))
	if err != nil {
		panic(err)
	}
	var entries []entry
	group := []any{uint16(0), uint16(1), uint16(5)}
	for i, n := range []int{16, 32, 48, 64, 256} {
		c := app.Shrink(src, n)
		full := image.NewRGBA(image.Rect(0, 0, n, n))
		for y := 0; y < c.H; y++ {
			copy(full.Pix[full.PixOffset(c.X, c.Y+y):], c.Pix[y*c.W*4:(y+1)*c.W*4])
		}
		var b bytes.Buffer
		if err := png.Encode(&b, full); err != nil {
			panic(err)
		}
		entries = append(entries, entry{3, i + 1, b.Bytes()})
		group = append(group, uint8(n), uint8(n), uint8(0), uint8(0), uint16(1), uint16(32), uint32(b.Len()), uint16(i+1))
	}
	entries = append(entries, entry{14, 1, pack(group...)}, entry{24, 1, []byte(manifest)})

	// 종류 → 번호 → 언어 순서의 세 단계 표
	kinds := []int{3, 14, 24}
	count := map[int]int{}
	for _, e := range entries {
		count[e.kind]++
	}
	dir := func(n int) []byte { return pack(uint32(0), uint32(0), uint16(0), uint16(0), uint16(0), uint16(n)) }
	level2 := 16 + 8*len(kinds)
	level3 := level2 + 16*len(kinds) + 8*len(entries)
	leaves := level3 + 24*len(entries)
	blob := leaves + 16*len(entries)

	root, second, third, leaf := dir(len(kinds)), []byte{}, []byte{}, []byte{}
	var data []byte
	var relocs []uint32
	at, n := level2, 0
	for _, k := range kinds {
		root = append(root, pack(uint32(k), uint32(at)|1<<31)...)
		second = append(second, dir(count[k])...)
		at += 16 + 8*count[k]
		for _, e := range entries {
			if e.kind != k {
				continue
			}
			second = append(second, pack(uint32(e.id), uint32(level3+24*n)|1<<31)...)
			third = append(append(third, dir(1)...), pack(uint32(1033), uint32(leaves+16*n))...)
			relocs = append(relocs, uint32(leaves+16*n))
			leaf = append(leaf, pack(uint32(blob+len(data)), uint32(len(e.data)), uint32(0), uint32(0))...)
			data = append(data, e.data...)
			for len(data)%8 != 0 {
				data = append(data, 0)
			}
			n++
		}
	}
	section := bytes.Join([][]byte{root, second, third, leaf, data}, nil)

	const header = 20 + 40
	out := pack(uint16(0x8664), uint16(1), uint32(0), uint32(header+len(section)+10*len(relocs)), uint32(1), uint16(0), uint16(0))
	out = append(out, ".rsrc\x00\x00\x00"...)
	out = append(out, pack(uint32(0), uint32(0), uint32(len(section)), uint32(header), uint32(header+len(section)), uint32(0),
		uint16(len(relocs)), uint16(0), uint32(0x40000040))...)
	out = append(out, section...)
	for _, r := range relocs {
		out = append(out, pack(r, uint32(0), uint16(3))...) // IMAGE_REL_AMD64_ADDR32NB
	}
	out = append(out, ".rsrc\x00\x00\x00"...)
	out = append(out, pack(uint32(0), uint16(1), uint16(0), uint8(3), uint8(0), uint32(4))...)
	if err := os.WriteFile(os.Args[1], out, 0o644); err != nil {
		panic(err)
	}
}

func pack(v ...any) []byte {
	var b bytes.Buffer
	for _, x := range v {
		if err := binary.Write(&b, binary.LittleEndian, x); err != nil {
			panic(err)
		}
	}
	return b.Bytes()
}
