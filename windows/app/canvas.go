package app

import (
	"image"
	"image/color"
	"image/draw"
	"math"
	"slices"
)

// Canvas는 알파를 미리 곱한 RGBA 그림이다. 원점 (X, Y)는 원래 캔버스에서 잘라낸 위치다.
type Canvas struct {
	W, H, X, Y int
	Pix        []uint8
}

func NewCanvas(w, h int) *Canvas { return &Canvas{W: w, H: h, Pix: make([]uint8, w*h*4)} }

func (c *Canvas) Clear() { clear(c.Pix) }

// Fill은 다각형을 부드러운 가장자리로 칠한다(겹친 부분도 칠한다).
func (c *Canvas) Fill(polys [][]Point, col color.NRGBA) {
	const sub = 4
	top, bottom := math.Inf(1), math.Inf(-1)
	for _, p := range polys {
		for _, q := range p {
			top, bottom = min(top, q.Y), max(bottom, q.Y)
		}
	}
	type hit struct {
		x   float64
		dir int
	}
	var hits []hit
	cover := make([]float64, c.W)
	for y := max(0, int(math.Floor(top))); y < min(c.H, int(math.Ceil(bottom))); y++ {
		clear(cover)
		for s := 0; s < sub; s++ {
			sy := float64(y) + (float64(s)+0.5)/sub
			hits = hits[:0]
			for _, p := range polys {
				for i, a := range p {
					b := p[(i+1)%len(p)]
					if (a.Y <= sy) != (b.Y <= sy) {
						dir := 1
						if a.Y > b.Y {
							dir = -1
						}
						hits = append(hits, hit{a.X + (sy-a.Y)*(b.X-a.X)/(b.Y-a.Y), dir})
					}
				}
			}
			slices.SortFunc(hits, func(a, b hit) int {
				if a.x < b.x {
					return -1
				}
				return 1
			})
			wind := 0
			for i := 0; i+1 < len(hits); i++ {
				if wind += hits[i].dir; wind == 0 {
					continue
				}
				l, r := max(0, hits[i].x), min(float64(c.W), hits[i+1].x)
				for x := int(l); x < c.W && float64(x) < r; x++ {
					cover[x] += max(0, min(r, float64(x+1))-max(l, float64(x))) / sub
				}
			}
		}
		for x, v := range cover {
			if v > 0 {
				a := min(1, v) * float64(col.A) / 255
				c.over((y*c.W+x)*4, float64(col.R)*a, float64(col.G)*a, float64(col.B)*a, a*255)
			}
		}
	}
}

func (c *Canvas) over(i int, r, g, b, a float64) {
	k, p := 1-a/255, c.Pix[i:i+4:i+4]
	p[0] = uint8(min(255, r+float64(p[0])*k+0.5))
	p[1] = uint8(min(255, g+float64(p[1])*k+0.5))
	p[2] = uint8(min(255, b+float64(p[2])*k+0.5))
	p[3] = uint8(min(255, a+float64(p[3])*k+0.5))
}

// Matrix는 x' = A·x + C·y + E, y' = B·x + D·y + F.
type Matrix struct{ A, B, C, D, E, F float64 }

func Identity() Matrix              { return Matrix{A: 1, D: 1} }
func Translate(x, y float64) Matrix { return Matrix{A: 1, D: 1, E: x, F: y} }
func ScaleBy(x, y float64) Matrix   { return Matrix{A: x, D: y} }
func (m Matrix) Then(n Matrix) Matrix { // m을 먼저, n을 나중에
	return Matrix{n.A*m.A + n.C*m.B, n.B*m.A + n.D*m.B, n.A*m.C + n.C*m.D, n.B*m.C + n.D*m.D, n.A*m.E + n.C*m.F + n.E, n.B*m.E + n.D*m.F + n.F}
}
func Around(x, y float64, m Matrix) Matrix { return Translate(-x, -y).Then(m).Then(Translate(x, y)) }

// Rotate는 시계 방향 회전이다(화면은 y가 아래쪽).
func Rotate(deg float64) Matrix {
	s, c := math.Sincos(deg * math.Pi / 180)
	return Matrix{A: c, B: s, C: -s, D: c}
}

// Draw는 src를 m으로 옮겨 그린다. 정수 연산으로 이웃한 네 점을 섞는다.
func (c *Canvas) Draw(src *Canvas, m Matrix) {
	if src.W == 0 || src.H == 0 {
		return
	}
	m = Translate(float64(src.X), float64(src.Y)).Then(m)
	x0, y0, x1, y1 := math.Inf(1), math.Inf(1), math.Inf(-1), math.Inf(-1)
	for _, q := range [][2]float64{{0, 0}, {float64(src.W), 0}, {0, float64(src.H)}, {float64(src.W), float64(src.H)}} {
		x, y := m.A*q[0]+m.C*q[1]+m.E, m.B*q[0]+m.D*q[1]+m.F
		x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
	}
	det := m.A*m.D - m.B*m.C
	ia, ib, ic, id := m.D/det, -m.B/det, -m.C/det, m.A/det
	left, right := max(0, int(x0)-1), min(c.W, int(x1)+2)
	stride := src.W * 4
	for y := max(0, int(y0)-1); y < min(c.H, int(y1)+2); y++ {
		dx, dy := float64(left)+0.5-m.E, float64(y)+0.5-m.F
		u, v := int((ia*dx+ic*dy-0.5)*65536), int((ib*dx+id*dy-0.5)*65536)
		du, dv := int(ia*65536), int(ib*65536)
		o := (y*c.W + left) * 4
		for x := left; x < right; x, o, u, v = x+1, o+4, u+du, v+dv {
			sx, sy := u>>16, v>>16
			if sx < -1 || sy < -1 || sx >= src.W || sy >= src.H {
				continue
			}
			fx, fy := u>>8&255, v>>8&255
			var px [4]int
			add := func(x, y, w int) {
				if x < 0 || y < 0 || x >= src.W || y >= src.H || w == 0 {
					return
				}
				p := src.Pix[y*stride+x*4:]
				px[0] += int(p[0]) * w
				px[1] += int(p[1]) * w
				px[2] += int(p[2]) * w
				px[3] += int(p[3]) * w
			}
			if sx >= 0 && sy >= 0 && sx+1 < src.W && sy+1 < src.H {
				i := sy*stride + sx*4
				p, q := src.Pix[i:i+8:i+8], src.Pix[i+stride:i+stride+8:i+stride+8]
				if p[3]|p[7]|q[3]|q[7] == 0 {
					continue
				}
				w00, w10, w01, w11 := (256-fx)*(256-fy), fx*(256-fy), (256-fx)*fy, fx*fy
				for k := 0; k < 4; k++ {
					px[k] = int(p[k])*w00 + int(p[k+4])*w10 + int(q[k])*w01 + int(q[k+4])*w11
				}
			} else {
				add(sx, sy, (256-fx)*(256-fy))
				add(sx+1, sy, fx*(256-fy))
				add(sx, sy+1, (256-fx)*fy)
				add(sx+1, sy+1, fx*fy)
			}
			a := px[3] >> 16
			if a == 0 && px[3] < 32768 {
				continue
			}
			k, d := 255-a, c.Pix[o:o+4:o+4]
			d[0] = uint8(min(255, px[0]>>16+(int(d[0])*k+127)/255))
			d[1] = uint8(min(255, px[1]>>16+(int(d[1])*k+127)/255))
			d[2] = uint8(min(255, px[2]>>16+(int(d[2])*k+127)/255))
			d[3] = uint8(min(255, a+(int(d[3])*k+127)/255))
		}
	}
}

// Shrink는 그림을 n×n으로 고르게 줄이고, 빈 가장자리를 잘라낸다.
func Shrink(img image.Image, n int) *Canvas {
	b := img.Bounds()
	src := image.NewRGBA(image.Rect(0, 0, b.Dx(), b.Dy()))
	draw.Draw(src, src.Bounds(), img, b.Min, draw.Src)
	type span struct {
		from int
		w    []float32
	}
	spans := func(size int) []span {
		o, k := make([]span, n), float64(size)/float64(n)
		for i := range o {
			c, r := (float64(i)+0.5)*k, max(1, k)
			from, to := max(0, int(math.Floor(c-r))), min(size, int(math.Ceil(c+r)))
			var sum float32
			for j := from; j < to; j++ {
				w := float32(max(0, r-math.Abs(float64(j)+0.5-c)))
				o[i].w = append(o[i].w, w)
				sum += w
			}
			o[i].from = from
			for j := range o[i].w {
				o[i].w[j] /= sum
			}
		}
		return o
	}
	h := make([]float32, n*b.Dy()*4)
	xs, ys := spans(b.Dx()), spans(b.Dy())
	for y := 0; y < b.Dy(); y++ {
		for x, s := range xs {
			o := h[(y*n+x)*4:]
			for j, w := range s.w {
				p := src.Pix[y*src.Stride+(s.from+j)*4:]
				for q := 0; q < 4; q++ {
					o[q] += float32(p[q]) * w
				}
			}
		}
	}
	full := NewCanvas(n, n)
	x0, y0, x1, y1 := n, n, 0, 0
	for y, s := range ys {
		for x := 0; x < n; x++ {
			var v [4]float32
			for j, w := range s.w {
				p := h[((s.from+j)*n+x)*4:]
				for q := 0; q < 4; q++ {
					v[q] += p[q] * w
				}
			}
			if v[3] < 0.5 {
				continue
			}
			for q := 0; q < 4; q++ {
				full.Pix[(y*n+x)*4+q] = uint8(v[q] + 0.5)
			}
			x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x+1), max(y1, y+1)
		}
	}
	if x1 <= x0 {
		return NewCanvas(0, 0)
	}
	c := NewCanvas(x1-x0, y1-y0)
	c.X, c.Y = x0, y0
	for y := 0; y < c.H; y++ {
		copy(c.Pix[y*c.W*4:(y+1)*c.W*4], full.Pix[((y+y0)*n+x0)*4:])
	}
	return c
}

func (c *Canvas) Image() *image.RGBA {
	return &image.RGBA{Pix: c.Pix, Stride: c.W * 4, Rect: image.Rect(0, 0, c.W, c.H)}
}
