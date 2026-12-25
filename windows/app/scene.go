package app

import (
	"fmt"
	"image/color"
	"image/png"
	"io/fs"
	"math"
	"slices"
)

var (
	ink    = color.NRGBA{74, 59, 97, 255}
	paper  = color.NRGBA{255, 251, 242, 255}
	accent = color.NRGBA{255, 158, 138, 255}
)

func faded(c color.NRGBA, a float64) color.NRGBA { c.A = uint8(a * 255); return c }

// Scene은 모델을 그림 한 장으로 그린다. K는 화면 배율 × 사용자가 고른 크기.
type Scene struct {
	fsys   fs.FS
	font   *Font
	rig    *Rig
	layers []*Canvas
	id     string
	K      float64
	out    *Canvas
	bubble *Canvas
	key    string
}

func NewScene(fsys fs.FS) (*Scene, error) {
	data, err := fs.ReadFile(fsys, "Fonts/Gaegu-Bold.ttf")
	if err != nil {
		return nil, err
	}
	f, err := ParseFont(data)
	return &Scene{fsys: fsys, font: f}, err
}

// Prepare는 캐릭터나 배율이 바뀌었을 때만 그림을 다시 읽는다.
func (s *Scene) Prepare(id string, k float64) error {
	if s.id == id && s.K == k {
		return nil
	}
	dir := "Characters/" + id
	rig, err := LoadRig(s.fsys, dir)
	if err != nil {
		return err
	}
	w, h := rig.Size()
	layers := make([]*Canvas, len(rig.Parts))
	for i, p := range rig.Parts {
		f, err := s.fsys.Open(dir + "/" + p.Image)
		if err != nil {
			return err
		}
		img, err := png.Decode(f)
		f.Close()
		if err != nil {
			return err
		}
		layers[i] = Shrink(img, int(w*k+0.5))
	}
	s.rig, s.layers, s.id, s.K, s.key = rig, layers, id, k, ""
	s.out = NewCanvas(int(max(240, w+20)*k+0.5), int((h+230)*k+0.5))
	return nil
}

func (s *Scene) Size() (int, int) { return s.out.W, s.out.H }

func (s *Scene) Render(m *Model) *Canvas {
	c := s.out
	c.Clear()
	w, h := s.rig.Size()
	k, W, H := s.K, float64(c.W), float64(c.H)

	key := fmt.Sprint(m.ShowCalendar, m.Now.Format("2006-01-02 15:04"), m.StatusLine())
	if key != s.key {
		s.key = key
		if m.ShowCalendar {
			s.bubble = s.calendar(m)
		} else {
			s.bubble = s.clock(m)
		}
	}
	x := (W - float64(s.bubble.W)) / 2
	side := s.rig.Bubble
	if m.Facing() < 0 {
		side = map[string]string{"left": "right", "right": "left"}[side]
	}
	switch side {
	case "right":
		x = W - 4*k - float64(s.bubble.W)
	case "left":
		x = 4 * k
	}
	c.Draw(s.bubble, Translate(math.Round(x), math.Round(H-(8+h)*k-float64(s.bubble.H))))

	t := float64(m.Now.UnixMilli()) / 1000
	happy := m.Now.Before(m.happyUntil) || m.Dragging
	face := s.rig.Expression(t, happy)
	breath := math.Sin(t*2*math.Pi/3.4) * 0.012 * orOne(s.rig.Breath)
	squash, hop, tilt, pivot := 0.0, 0.0, math.Sin(t*2*math.Pi/6.5)*1.2*orOne(s.rig.Tilt), 1.0
	if since := m.Now.Sub(m.pokedAt).Seconds(); since >= 0 && since < 0.7 {
		squash = math.Sin(since*18) * math.Exp(-since*6) * 0.16
	}
	if m.Notice != "" {
		hop = math.Abs(math.Sin(t*5)) * 14 * k
	}
	if m.Dragging {
		tilt, pivot = math.Sin(t*7)*7, 0
	}
	width := w * k
	whole := Around(width/2, width, ScaleBy(math.Copysign(max(0.04, math.Abs(m.Facing())), m.Facing()), 1)).Then(Around(width/2, width, ScaleBy(1-breath+squash, 1+breath-squash))).
		Then(Around(width/2, width*pivot, Rotate(tilt))).
		Then(Translate((W-width)/2, H-6*k-width-hop))
	clock := func(mo *Motion) float64 {
		if mo != nil && mo.Gait != "" {
			return m.WalkTime()
		}
		return t
	}
	for i, p := range s.rig.Parts {
		if len(p.Show) > 0 && !slices.Contains(p.Show, face) {
			continue
		}
		q := Around(p.Anchor[0]*width, p.Anchor[1]*width, Rotate(p.Motion.Angle(clock(p.Motion))))
		if j, ok := s.rig.Joints[p.Joint]; ok {
			q = q.Then(Around(j.Anchor[0]*width, j.Anchor[1]*width, Rotate(j.Motion.Angle(clock(&j.Motion)))))
		}
		c.Draw(s.layers[i], q.Then(whole))
	}
	return c
}

// text는 가운데 정렬로 쓴다. top은 줄의 윗선.
func (s *Scene) text(c *Canvas, str string, size, center, top float64, col color.NRGBA) {
	size *= 1.15
	polys, w := s.font.Text(str, size)
	base := top + s.font.Ascent/s.font.Em*size
	for _, p := range polys {
		for i := range p {
			p[i] = Point{(p[i].X + center - w/2) * s.K, (p[i].Y + base) * s.K}
		}
	}
	c.Fill(polys, col)
}

func (s *Scene) width(str string, size float64) float64 {
	_, w := s.font.Text(str, size*1.15)
	return w
}
func (s *Scene) line(size float64) float64 {
	return (s.font.Ascent + s.font.Descent) / s.font.Em * size * 1.15
}

func (s *Scene) card(w, h float64) *Canvas {
	c := NewCanvas(int(math.Ceil((w+4)*s.K)), int(math.Ceil((h+4)*s.K)))
	shape := bubblePath(w, h)
	c.Fill([][]Point{s.grow(shape, 1.25)}, ink)
	c.Fill([][]Point{s.grow(shape, -1.25)}, paper)
	return c
}

// grow는 윤곽을 바깥(+)이나 안쪽(-)으로 옮기고 2칸 띄워 화면 배율로 바꾼다.
func (s *Scene) grow(p []Point, d float64) []Point {
	out := make([]Point, len(p))
	for i, q := range p {
		a, b := p[(i+len(p)-1)%len(p)], p[(i+1)%len(p)]
		n1, n2 := normal(a, q), normal(q, b)
		nx, ny := n1.X+n2.X, n1.Y+n2.Y
		f := 2 * d / max(0.8, nx*nx+ny*ny)
		out[i] = Point{(q.X + nx*f + 2) * s.K, (q.Y + ny*f + 2) * s.K}
	}
	return out
}

func normal(a, b Point) Point {
	l := math.Hypot(b.X-a.X, b.Y-a.Y)
	return Point{(b.Y - a.Y) / l, (a.X - b.X) / l}
}

// bubblePath는 아래 가운데에 꼬리가 달린 말풍선이다(시계 방향).
func bubblePath(w, h float64) []Point {
	const r = 18.0
	b, m := h-10, w/2
	var p []Point
	arc := func(cx, cy, from float64) {
		for i := 0; i <= 10; i++ {
			sin, cos := math.Sincos((from + float64(i)*9) * math.Pi / 180)
			p = append(p, Point{cx + r*cos, cy + r*sin})
		}
	}
	quad := func(c, e Point) {
		a := p[len(p)-1]
		for i := 1; i <= 8; i++ {
			t := float64(i) / 8
			u := 1 - t
			p = append(p, Point{u*u*a.X + 2*u*t*c.X + t*t*e.X, u*u*a.Y + 2*u*t*c.Y + t*t*e.Y})
		}
	}
	arc(w-r, r, -90)
	arc(w-r, b-r, 0)
	p = append(p, Point{m + 9, b})
	quad(Point{m + 5, b + 7}, Point{m - 3, h})
	quad(Point{m - 3, b + 5}, Point{m - 8, b})
	arc(r, b-r, 90)
	arc(r, r, 180)
	return p
}

func (s *Scene) clock(m *Model) *Canvas {
	now, status := m.Now.Format("15:04"), m.StatusLine()
	w, h := s.width(now, 32), s.line(32)
	if status != "" {
		w, h = max(w, s.width(status, 14)), h+s.line(14)
	}
	w += 40
	c := s.card(w, h+26)
	s.text(c, now, 32, w/2+2, 10, ink)
	if status != "" {
		s.text(c, status, 14, w/2+2, 10+s.line(32), ink)
	}
	return c
}

func (s *Scene) calendar(m *Model) *Canvas {
	const cell, row = 25.0, 22.0
	week := []string{"일", "월", "화", "수", "목", "금", "토"}
	days := MonthDays(m.Now)
	w, head := cell*7+22, 10+s.line(18)+4
	grid := head + s.line(10) + 1
	c := s.card(w, grid+row*math.Ceil(float64(len(days))/7)+20)
	s.text(c, fmt.Sprintf("%d월 %d일 %s요일", int(m.Now.Month()), m.Now.Day(), week[m.Now.Weekday()]), 18, w/2+2, 12, ink)
	center := func(i int) float64 { return 2 + 11 + cell*(float64(i%7)+0.5) }
	for i, d := range week {
		col := faded(ink, 0.7)
		if i == 0 {
			col = accent
		}
		s.text(c, d, 10, center(i), head+2, col)
	}
	for i, d := range days {
		if d == 0 {
			continue
		}
		y := grid + 2 + row*float64(i/7)
		if d == m.Now.Day() {
			dot := make([]Point, 40)
			for j := range dot {
				sin, cos := math.Sincos(float64(j) / 40 * 2 * math.Pi)
				dot[j] = Point{(center(i) + 10.5*cos) * s.K, (y + row/2 + 10.5*sin) * s.K}
			}
			c.Fill([][]Point{dot}, faded(accent, 0.55))
		}
		s.text(c, fmt.Sprint(d), 11, center(i), y+(row-s.line(11))/2, ink)
	}
	return c
}
