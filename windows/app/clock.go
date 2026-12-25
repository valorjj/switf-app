// Package app은 운영체제와 무관한 시계·자세·그리기 코드다. Mac에서도 테스트할 수 있다.
package app

import (
	"fmt"
	"math"
	"time"
)

type Status int

const (
	DayOff Status = iota
	Working
	Done
)

// Schedule은 요일(0=일 … 6=토)별 퇴근 시각이다. 값은 자정부터의 분이고, 없으면 쉬는 날이다.
type Schedule map[int]int

func DefaultSchedule() Schedule { return Schedule{1: 1080, 2: 1080, 3: 1080, 4: 1080, 5: 1080} }

func (s Schedule) At(now time.Time) (Status, time.Duration) {
	m, ok := s[int(now.Weekday())]
	if !ok {
		return DayOff, 0
	}
	end := time.Date(now.Year(), now.Month(), now.Day(), m/60, m%60, 0, 0, now.Location())
	if now.Before(end) {
		return Working, end.Sub(now)
	}
	return Done, 0
}

// RestAfter만큼 앉아 있으면 엎드리고, SleepAfter만큼 지나면 몸을 말고 잔다.
const (
	RestAfter  = 10 * time.Minute
	SleepAfter = 30 * time.Minute
)

// Pose는 시간에 따라 보일 자세다. sat은 마지막으로 건드린 뒤 지난 시간.
// 누리는 눕거나 자는 사진이 없어서 언제나 앉아 있는다.
func Pose(pet string, s Status, celebrating bool, sat time.Duration) string {
	switch {
	case celebrating || pet == Nuri:
		return pet + "-sitting"
	case sat >= SleepAfter:
		return pet + "-sleeping"
	case s == Done || sat >= RestAfter:
		return pet + "-lying"
	}
	return pet + "-sitting"
}

func HoursMinutes(d time.Duration) string {
	m := int(math.Ceil(d.Minutes()))
	return fmt.Sprintf("%d:%02d", m/60, m%60)
}

func MinutesSeconds(d time.Duration) string {
	s := int(math.Ceil(d.Seconds()))
	return fmt.Sprintf("%02d:%02d", s/60, s%60)
}

// MonthDays는 일요일부터 시작하는 이번 달 칸이다. 빈칸은 0.
func MonthDays(now time.Time) []int {
	first := time.Date(now.Year(), now.Month(), 1, 12, 0, 0, 0, now.Location())
	days := make([]int, int(first.Weekday()))
	for d := 1; d <= first.AddDate(0, 1, -1).Day(); d++ {
		days = append(days, d)
	}
	return days
}
