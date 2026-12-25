// 윈도우에서 보일 화면을 PNG로 미리 그린다: go run ./windows/snapshot out.png
package main

import (
	"image"
	"image/color"
	"image/draw"
	"image/png"
	"os"
	"time"

	resources "mongle/Resources"
	"mongle/windows/app"
)

func main() {
	s, err := app.NewScene(resources.FS)
	if err != nil {
		panic(err)
	}
	out := image.NewRGBA(image.Rect(0, 0, 1700, 700))
	draw.Draw(out, out.Bounds(), image.NewUniform(color.RGBA{153, 191, 204, 255}), image.Point{}, draw.Src)
	draw.Draw(out, image.Rect(1050, 0, 1700, 700), image.NewUniform(color.RGBA{28, 28, 28, 255}), image.Point{}, draw.Src)
	x := 0
	for i, id := range []string{"bori-sitting", "bori-lying", "bori-sitting", "bori-sleeping"} {
		m := app.NewModel("", time.Date(2026, 12, 25, 11, 1, 2, 0, time.Local))
		if i == 1 || i == 2 {
			m.Poke()
			m.Now = m.Now.Add(time.Second)
		}
		if i == 2 {
			m.ShowCalendar = false
			m.StartTimer(25)
		}
		if err := s.Prepare(id, 1.5); err != nil {
			panic(err)
		}
		c := s.Render(m)
		draw.Draw(out, image.Rect(x, 690-c.H, x+c.W, 690), c.Image(), image.Point{}, draw.Over)
		x += c.W
	}
	f, err := os.Create(os.Args[1])
	if err != nil {
		panic(err)
	}
	defer f.Close()
	if err := png.Encode(f, out); err != nil {
		panic(err)
	}
}
