package app

import (
	"encoding/json"
	"os"
	"path/filepath"
	"time"
)

// Settings는 이 PC에만 저장되는 설정이다.
type Settings struct {
	Schedule  Schedule
	Scale     float64
	Character string
	Anchor    *[2]int // 아래 가운데의 화면 좌표
}

const Auto = "auto"

// Choices는 메뉴에 보이는 캐릭터 순서다.
var Choices = []struct{ ID, Name string }{
	{Auto, "보리 (자동)"}, {"bori-sitting", "보리 (앉음)"}, {"bori-lying", "보리 (엎드림)"}, {"moka", "모카"},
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

	noticeUntil, happyUntil, pokedAt time.Time
	next                             string // 전환 중인 캐릭터
	fadeAt                           time.Time
	file                             string
}

func NewModel(file string, now time.Time) *Model {
	m := &Model{Now: now, SittingSince: now, file: file, Beep: func() {},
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
	if m.Character != Auto {
		return m.Character
	}
	s, _ := m.Schedule.At(m.Now)
	if Lying(s, m.Notice != "", m.Now.Sub(m.SittingSince)) {
		return "bori-lying"
	}
	return "bori-sitting"
}

func (m *Model) WakeUp() { m.SittingSince = m.Now }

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
	if m.next == "" {
		if w := m.wanted(); w != m.Shown && !m.Dragging {
			m.next, m.fadeAt = w, now
		}
	} else if m.next != m.Shown && now.Sub(m.fadeAt) >= fade {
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
