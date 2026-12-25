package app

import (
	"encoding/binary"
	"errors"
)

type Point struct{ X, Y float64 }

// Font는 글자 윤곽만 읽는 작은 TrueType 해석기다. 외부 라이브러리를 쓰지 않으려고 둔다.
type Font struct {
	glyf, loca, hmtx, cmap []byte
	long, wide             bool
	metrics                int
	Em, Ascent, Descent    float64
}

func u16(b []byte, i int) int { return int(binary.BigEndian.Uint16(b[i:])) }
func i16(b []byte, i int) int { return int(int16(binary.BigEndian.Uint16(b[i:]))) }
func u32(b []byte, i int) int { return int(binary.BigEndian.Uint32(b[i:])) }

func ParseFont(d []byte) (*Font, error) {
	t := map[string][]byte{}
	for i := 0; i < u16(d, 4); i++ {
		r := 12 + i*16
		t[string(d[r:r+4])] = d[u32(d, r+8) : u32(d, r+8)+u32(d, r+12)]
	}
	for _, n := range []string{"head", "hhea", "hmtx", "loca", "glyf", "cmap"} {
		if t[n] == nil {
			return nil, errors.New("글꼴에 표가 없습니다: " + n)
		}
	}
	f := &Font{glyf: t["glyf"], loca: t["loca"], hmtx: t["hmtx"], long: i16(t["head"], 50) == 1,
		metrics: u16(t["hhea"], 34), Em: float64(u16(t["head"], 18)),
		Ascent: float64(i16(t["hhea"], 4)), Descent: float64(-i16(t["hhea"], 6))}
	c := t["cmap"]
	for i := 0; i < u16(c, 2); i++ {
		s := c[u32(c, 8+i*8):]
		if u16(c, 4+i*8) == 3 && u16(s, 0) == 12 {
			f.cmap, f.wide = s, true
		} else if u16(c, 4+i*8) == 3 && u16(s, 0) == 4 && !f.wide {
			f.cmap = s
		}
	}
	if f.cmap == nil {
		return nil, errors.New("글꼴에 유니코드 표가 없습니다")
	}
	return f, nil
}

func (f *Font) index(r rune) int {
	c, n := f.cmap, int(r)
	if f.wide {
		for i := 0; i < u32(c, 12); i++ {
			g := 16 + i*12
			if n >= u32(c, g) && n <= u32(c, g+4) {
				return u32(c, g+8) + n - u32(c, g)
			}
		}
		return 0
	}
	seg := u16(c, 6)
	for i := 0; i < seg; i += 2 {
		if n > u16(c, 14+i) {
			continue
		}
		start := u16(c, 16+seg+i)
		if n < start {
			return 0
		}
		delta, at := u16(c, 16+2*seg+i), 16+3*seg+i
		off := u16(c, at)
		if off == 0 {
			return (n + delta) & 0xffff
		}
		if g := u16(c, at+off+2*(n-start)); g != 0 {
			return (g + delta) & 0xffff
		}
		return 0
	}
	return 0
}

func (f *Font) advance(g int) float64 { return float64(u16(f.hmtx, 4*min(g, f.metrics-1))) }

// outline은 글자 윤곽을 직선으로 잘게 나눈 다각형들이다. 글꼴 단위, y는 위쪽이 +.
func (f *Font) outline(g, depth int) [][]Point {
	at := func(i int) int {
		if f.long {
			return u32(f.loca, i*4)
		}
		return 2 * u16(f.loca, i*2)
	}
	if at(g) == at(g+1) || depth > 5 {
		return nil
	}
	d := f.glyf[at(g):]
	contours, p := i16(d, 0), 10
	var out [][]Point
	if contours < 0 {
		for more := true; more; {
			flags, child := u16(d, p), u16(d, p+2)
			p += 4
			var dx, dy float64
			if flags&1 != 0 {
				dx, dy = float64(i16(d, p)), float64(i16(d, p+2))
				p += 4
			} else {
				dx, dy = float64(int8(d[p])), float64(int8(d[p+1]))
				p += 2
			}
			a, b, c, e := 1.0, 0.0, 0.0, 1.0
			f2 := func() float64 { v := float64(i16(d, p)) / 16384; p += 2; return v }
			switch {
			case flags&8 != 0:
				a = f2()
				e = a
			case flags&0x40 != 0:
				a, e = f2(), f2()
			case flags&0x80 != 0:
				a, b, c, e = f2(), f2(), f2(), f2()
			}
			for _, poly := range f.outline(child, depth+1) {
				for i, q := range poly {
					poly[i] = Point{a*q.X + c*q.Y + dx, b*q.X + e*q.Y + dy}
				}
				out = append(out, poly)
			}
			more = flags&0x20 != 0
		}
		return out
	}
	ends := make([]int, contours)
	for i := range ends {
		ends[i] = u16(d, p)
		p += 2
	}
	if contours == 0 {
		return nil
	}
	p += 2 + u16(d, p)
	n := ends[contours-1] + 1
	flags := make([]byte, 0, n)
	for len(flags) < n {
		v := d[p]
		p++
		flags = append(flags, v)
		if v&8 != 0 {
			for k := int(d[p]); k > 0; k-- {
				flags = append(flags, v)
			}
			p++
		}
	}
	coords := func(short, same byte) []float64 {
		o, v := make([]float64, n), 0
		for i := range o {
			switch fl := flags[i]; {
			case fl&short != 0:
				if fl&same != 0 {
					v += int(d[p])
				} else {
					v -= int(d[p])
				}
				p++
			case fl&same == 0:
				v += i16(d, p)
				p += 2
			}
			o[i] = float64(v)
		}
		return o
	}
	xs := coords(2, 16)
	ys := coords(4, 32)
	first := 0
	for _, last := range ends {
		m := last - first + 1
		if m > 1 {
			out = append(out, flatten(m, func(i int) (Point, bool) {
				k := first + i%m
				return Point{xs[k], ys[k]}, flags[k]&1 != 0
			}))
		}
		first = last + 1
	}
	return out
}

func flatten(n int, at func(int) (Point, bool)) []Point {
	mid := func(a, b Point) Point { return Point{(a.X + b.X) / 2, (a.Y + b.Y) / 2} }
	start, on := at(0)
	if !on {
		if last, lastOn := at(n - 1); lastOn {
			start = last
		} else {
			start = mid(start, last)
		}
	}
	out, cur := []Point{start}, start
	curve := func(c, e Point) {
		for i := 1; i <= 6; i++ {
			t := float64(i) / 6
			u := 1 - t
			out = append(out, Point{u*u*cur.X + 2*u*t*c.X + t*t*e.X, u*u*cur.Y + 2*u*t*c.Y + t*t*e.Y})
		}
		cur = e
	}
	var ctrl *Point
	for i := 0; i <= n; i++ {
		p, on := at(i)
		if i == n {
			p, on = start, true
		}
		switch {
		case on && ctrl != nil:
			curve(*ctrl, p)
			ctrl = nil
		case on:
			out, cur = append(out, p), p
		case ctrl != nil:
			curve(*ctrl, mid(*ctrl, p))
			ctrl = &p
		default:
			ctrl = &p
		}
	}
	return out
}

// Text는 (0,0) 기준선에서 시작하는 글자 윤곽과 폭을 돌려준다. 숫자는 폭을 맞춰 시계가 흔들리지 않게 한다.
func (f *Font) Text(s string, size float64) ([][]Point, float64) {
	k, x, digit := size/f.Em, 0.0, 0.0
	for r := '0'; r <= '9'; r++ {
		digit = max(digit, f.advance(f.index(r)))
	}
	var out [][]Point
	for _, r := range s {
		g := f.index(r)
		w, shift := f.advance(g), 0.0
		if r >= '0' && r <= '9' {
			shift, w = (digit-w)/2, digit
		}
		for _, poly := range f.outline(g, 0) {
			for i, q := range poly {
				poly[i] = Point{(x + shift + q.X) * k, -q.Y * k}
			}
			out = append(out, poly)
		}
		x += w
	}
	return out, x * k
}
