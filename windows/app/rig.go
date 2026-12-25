package app

import (
	"encoding/json"
	"fmt"
	"io/fs"
	"math"
	"path"
	"slices"
)

type Motion struct{ Degrees, Period, Rest, Phase float64 }

// Angle은 Mac 버전(Rig.swift)과 같은 식이다.
func (m *Motion) Angle(t float64) float64 {
	if m == nil || m.Period <= 0 {
		return 0
	}
	rest := math.Max(0, m.Rest)
	u := math.Mod(t+m.Phase, m.Period+rest)
	if u < 0 || u >= m.Period {
		return 0
	}
	x := u / m.Period
	if rest == 0 {
		return m.Degrees * math.Sin(2*math.Pi*x)
	}
	return m.Degrees * math.Sin(4*math.Pi*x) * math.Sin(math.Pi*x)
}

type Part struct {
	Image  string
	Anchor []float64
	Motion *Motion
	Show   []string
	Joint  string
}

type Joint struct {
	Anchor []float64
	Motion Motion
}

type Rig struct {
	Name       string
	Parts      []Part
	Joints     map[string]Joint
	Scale, Top float64
	Bubble     string
	// 숨쉬기와 몸 갸웃거림의 세기. 없으면 1
	Breath, Tilt *float64
}

func LoadRig(fsys fs.FS, dir string) (*Rig, error) {
	data, err := fs.ReadFile(fsys, path.Join(dir, "rig.json"))
	if err != nil {
		return nil, err
	}
	var r Rig
	if err := json.Unmarshal(data, &r); err != nil {
		return nil, err
	}
	for i := range r.Parts {
		p := &r.Parts[i]
		if len(p.Anchor) == 0 {
			p.Anchor = []float64{0.5, 0.5}
		}
		if j, ok := r.Joints[p.Joint]; len(p.Anchor) != 2 || p.Joint != "" && (!ok || len(j.Anchor) != 2) {
			return nil, fmt.Errorf("%s: 파츠 설정이 올바르지 않습니다: %s", dir, p.Image)
		}
	}
	return &r, nil
}

// Size는 배율 1에서 캐릭터가 차지하는 폭과 높이다.
func (r *Rig) Size() (w, h float64) {
	s := r.Scale
	if s == 0 {
		s = 1
	}
	w = 220 * min(2, max(0.5, s))
	return w, w * (1 - min(0.9, max(0, r.Top)))
}

func orOne(v *float64) float64 {
	if v == nil {
		return 1
	}
	return *v
}

func (r *Rig) Expression(t float64, happy bool) string {
	has := func(e string) bool {
		return slices.ContainsFunc(r.Parts, func(p Part) bool { return slices.Contains(p.Show, e) })
	}
	if happy && has("happy") {
		return "happy"
	}
	if has("blink") && math.Mod(t, 4.3) < 0.14 {
		return "blink"
	}
	return "normal"
}
