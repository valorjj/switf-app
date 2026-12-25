package app

import (
	"math"
	"time"
)

// Stroll은 제자리에서 걸어 나갔다가 돌아오는 산책이다(Stroll.swift와 같은 규칙). 거리는 배율 1 기준.
type Stroll struct {
	Start               time.Time
	Direction, Distance float64
}

const (
	StrollSpeed    = 48.0 // 발이 미끄러져 보이지 않는 속도(초당)
	StrollInterval = 4 * time.Minute
)

func NewStroll(start time.Time, left, right float64) *Stroll {
	room := max(left, right)
	if room < 80 {
		return nil
	}
	s := &Stroll{Start: start, Direction: -1, Distance: min(480, room)}
	if right > left {
		s.Direction = 1
	}
	return s
}

// StrollTurning은 끝에서 멈춰 돌아서는 시간(초)이다.
const StrollTurning = 1.1

func (s *Stroll) outbound() float64 { return s.Distance / StrollSpeed }

// WalkTime은 실제로 걸은 시간(초)이다. 서 있는 동안에는 늘지 않아 발도 멈춘다.
func (s *Stroll) WalkTime(now time.Time) float64 {
	t := max(0, now.Sub(s.Start).Seconds())
	if t >= s.outbound() {
		t = max(s.outbound(), t-StrollTurning)
	}
	return min(2*s.outbound(), t)
}

func (s *Stroll) Offset(now time.Time) float64 {
	w := s.WalkTime(now) * StrollSpeed
	if w >= s.Distance {
		w = max(0, 2*s.Distance-w)
	}
	return s.Direction * w
}

// Facing은 바라보는 쪽이다. 오른쪽이 1, 왼쪽이 -1이고 돌아서는 동안에는 그 사이를 지난다.
func (s *Stroll) Facing(now time.Time) float64 {
	p := (now.Sub(s.Start).Seconds() - s.outbound()) / StrollTurning
	return s.Direction * math.Cos(math.Pi*min(1, max(0, (p-0.3)/0.4)))
}

func (s *Stroll) Finished(now time.Time) bool {
	return now.Sub(s.Start).Seconds() >= 2*s.outbound()+StrollTurning
}
