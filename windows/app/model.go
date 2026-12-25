package app

import (
	"encoding/json"
	"math"
	"os"
	"path/filepath"
	"strings"
	"time"
)

// Settings는 이 PC에만 저장되는 설정이다.
type Settings struct {
	Schedule  Schedule
	Scale     float64
	Character string
	NoStrolls bool    // 가끔 하는 산책 끄기
	Anchor    *[2]int // 아래 가운데의 화면 좌표
}

// 시간에 따라 자세를 바꾸는 항목. 값은 설정에 저장되므로 바꾸지 않는다.
const (
	Auto  = "auto"
	Nuri  = "nuri"
	Aeong = "aeong"
)

// Pet은 고른 항목이 어느 동물인지 알려 준다.
func (m *Model) Pet() string {
	for _, pet := range []string{Nuri, Aeong} {
		if strings.HasPrefix(m.Character, pet) {
			return pet
		}
	}
	return "bori"
}

func (m *Model) isAuto() bool {
	return m.Character == Auto || m.Character == Nuri || m.Character == Aeong
}
func (m *Model) Walking() bool { return strings.HasSuffix(m.Shown, "-walking") }

// Choices는 메뉴에 보이는 캐릭터 순서다.
var Choices = []struct{ ID, Name string }{
	{Auto, "보리"}, {Aeong, "애옹이"}, {Nuri, "누리"},
	{"bori-sitting", "보리 (앉음)"}, {"bori-lying", "보리 (엎드림)"}, {"bori-sleeping", "보리 (잠)"},
	{"aeong-sitting", "애옹이 (앉음)"}, {"aeong-lying", "애옹이 (엎드림)"}, {"aeong-sleeping", "애옹이 (잠)"},
}

type Model struct {
	Settings
	Now          time.Time
	Shown        string // 지금 보이는 캐릭터
	ShowCalendar bool
	Dragging     bool
	Notice       string
	Timer        time.Time
	SittingSince time.Time
	Beep         func()
	Stroll       *Stroll
	Room         func() (left, right float64) // 산책할 수 있는 여유(배율 1 기준)

	nextStroll                       time.Duration
	lastFacing, lastWalk             float64
	noticeUntil, happyUntil, pokedAt time.Time
	next                             string // 전환 중인 캐릭터
	fadeAt                           time.Time
	file                             string
}

func NewModel(file string, now time.Time) *Model {
	m := &Model{Now: now, SittingSince: now, file: file, Beep: func() {}, lastFacing: 1, nextStroll: StrollInterval,
		Room:     func() (float64, float64) { return 0, 0 },
		Settings: Settings{Schedule: DefaultSchedule(), Scale: 1, Character: Auto}}
	if data, err := os.ReadFile(file); err == nil {
		s := m.Settings
		s.Schedule = nil
		if json.Unmarshal(data, &s) == nil && s.Schedule != nil {
			m.Settings = s
		}
	}
	m.Scale = min(1.6, max(0.6, m.Scale))
	known := false
	for _, c := range Choices {
		known = known || c.ID == m.Character
	}
	if !known {
		m.Character = Auto
	}
	m.Shown = m.wanted()
	return m
}

func (m *Model) Save() error {
	if m.file == "" {
		return nil
	}
	data, err := json.MarshalIndent(m.Settings, "", "  ")
	if err == nil {
		err = os.MkdirAll(filepath.Dir(m.file), 0o755)
	}
	if err != nil {
		return err
	}
	if err = os.WriteFile(m.file+".tmp", data, 0o644); err != nil {
		return err
	}
	return os.Rename(m.file+".tmp", m.file)
}

func (m *Model) wanted() string {
	if m.Stroll != nil {
		return m.Pet() + "-walking"
	}
	if !m.isAuto() {
		return m.Character
	}
	s, _ := m.Schedule.At(m.Now)
	return Pose(m.Pet(), s, m.Notice != "", m.Now.Sub(m.SittingSince))
}

func (m *Model) WakeUp() {
	m.SittingSince, m.nextStroll = m.Now, StrollInterval
	m.StopStroll()
}

func (m *Model) StartStroll() {
	m.WakeUp()
	m.ShowCalendar = false
	m.beginStroll()
}

func (m *Model) beginStroll() {
	left, right := m.Room()
	m.Stroll = NewStroll(m.Now.Add(500*time.Millisecond), left, right) // 나타난 뒤에 걷기 시작한다
}

func (m *Model) StopStroll() {
	if m.Stroll != nil {
		m.lastFacing, m.lastWalk = math.Copysign(1, m.Stroll.Facing(m.Now)), m.Stroll.WalkTime(m.Now)
	}
	m.Stroll = nil
}

// WalkTime은 걸음 동작의 시간이다. 서 있으면 멈춘다.
func (m *Model) WalkTime() float64 {
	if m.Stroll != nil {
		return m.Stroll.WalkTime(m.Now)
	}
	return m.lastWalk
}

// Facing은 걷는 그림이 바라보는 쪽이다. 다른 자세는 언제나 원래 방향이다.
func (m *Model) Facing() float64 {
	switch {
	case !m.Walking():
		return 1
	case m.Stroll != nil:
		return m.Stroll.Facing(m.Now)
	}
	return m.lastFacing
}

func (m *Model) updateStroll() {
	if m.Stroll != nil && m.Stroll.Finished(m.Now) {
		m.StopStroll()
	}
	sat := m.Now.Sub(m.SittingSince)
	if s, _ := m.Schedule.At(m.Now); m.NoStrolls || m.Stroll != nil || !m.isAuto() || sat < m.nextStroll || sat >= RestAfter ||
		s == Done || m.Notice != "" || m.ShowCalendar || m.Dragging {
		return
	}
	m.nextStroll += StrollInterval
	m.beginStroll()
}

func (m *Model) Select(id string) {
	m.Character = id
	m.WakeUp()
	m.Shown, m.next = m.wanted(), ""
	m.Save()
}

func (m *Model) Poke() {
	m.ShowCalendar = !m.ShowCalendar
	m.WakeUp()
	m.pokedAt = m.Now
	if h := m.Now.Add(2500 * time.Millisecond); h.After(m.happyUntil) {
		m.happyUntil = h
	}
}

func (m *Model) StartTimer(minutes int) {
	m.WakeUp()
	m.Timer = m.Now.Add(time.Duration(minutes) * time.Minute)
	m.ShowCalendar = false
}

func (m *Model) celebrate(text string) {
	m.Notice, m.ShowCalendar = text, false
	m.WakeUp()
	m.noticeUntil = m.Now.Add(12 * time.Second)
	m.happyUntil = m.noticeUntil
	m.Beep()
}

const fade = 350 * time.Millisecond

// Tick은 시간을 now로 옮긴다. 보이는 캐릭터가 바뀌면 true.
func (m *Model) Tick(now time.Time) bool {
	before, _ := m.Schedule.At(m.Now)
	gap := now.Sub(m.Now)
	m.Now = now
	if m.Notice != "" && now.After(m.noticeUntil) {
		m.Notice = ""
	}
	if !m.Timer.IsZero() && !now.Before(m.Timer) {
		m.Timer = time.Time{}
		m.celebrate("시간 다 됐어요!")
	}
	if after, _ := m.Schedule.At(now); before == Working && after == Done && gap < time.Minute {
		m.celebrate("퇴근이다!")
	}
	m.updateStroll()
	if m.next == "" {
		if w := m.wanted(); w != m.Shown && !m.Dragging {
			m.next, m.fadeAt = w, now
		}
	} else if m.next != m.Shown && now.Sub(m.fadeAt) >= fade {
		m.next = m.wanted()
		m.Shown = m.next
		return true
	} else if now.Sub(m.fadeAt) >= 2*fade {
		m.next = ""
	}
	return false
}

// Opacity는 자세가 바뀔 때 사라졌다 나타나는 정도(0~1)다.
func (m *Model) Opacity() float64 {
	if m.next == "" {
		return 1
	}
	t := float64(m.Now.Sub(m.fadeAt)) / float64(fade)
	return min(1, max(0, max(1-t, t-1)))
}

func (m *Model) StatusLine() string {
	if m.Notice != "" {
		return m.Notice
	}
	if !m.Timer.IsZero() {
		return "타이머 " + MinutesSeconds(m.Timer.Sub(m.Now))
	}
	switch s, left := m.Schedule.At(m.Now); s {
	case Working:
		return "퇴근까지 " + HoursMinutes(left)
	case Done:
		return "오늘도 수고했어요"
	}
	return ""
}
