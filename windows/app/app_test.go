package app

import (
	"os"
	"path/filepath"
	"testing"
	"time"

	resources "bori/Resources"
)

func at(d, h, m, s int) time.Time { return time.Date(2026, 12, d, h, m, s, 0, time.UTC) }

func TestClock(t *testing.T) {
	s := DefaultSchedule()
	for _, c := range []struct {
		now  time.Time
		want Status
	}{{at(25, 17, 59, 0), Working}, {at(25, 18, 0, 0), Done}, {at(26, 15, 0, 0), DayOff}} {
		if got, _ := s.At(c.now); got != c.want {
			t.Errorf("%v: %v", c.now, got)
		}
	}
	if HoursMinutes(8280*time.Second) != "2:18" || HoursMinutes(30*time.Second) != "0:01" || MinutesSeconds(25*time.Minute) != "25:00" {
		t.Error("시간 표시")
	}
	if g := MonthDays(at(25, 9, 0, 0)); len(g) != 33 || g[1] != 0 || g[2] != 1 {
		t.Error("달력", g)
	}
}

func run(m *Model, from time.Time, d time.Duration) time.Time {
	for t := from; t.Before(from.Add(d)); t = t.Add(40 * time.Millisecond) {
		m.Tick(t)
	}
	return from.Add(d)
}

func TestAutomaticPose(t *testing.T) {
	now := at(25, 17, 0, 0)
	m := NewModel("", now)
	now = run(m, now, 9*time.Minute+58*time.Second)
	if m.Shown != "bori-sitting" {
		t.Fatal("10분 전에는 앉아 있어야 한다")
	}
	now = run(m, now, 4*time.Second)
	if m.Shown != "bori-lying" || m.Opacity() != 1 {
		t.Fatal("10분 뒤에는 엎드린다", m.Shown, m.Opacity())
	}
	now = run(m, now, 20*time.Minute)
	if m.Shown != "bori-sleeping" {
		t.Fatal("30분 뒤에는 잔다", m.Shown)
	}
	m.Poke()
	now = run(m, now, 2*time.Second)
	if m.Shown != "bori-sitting" {
		t.Fatal("클릭하면 앉는다")
	}
	beeps := 0
	m.Beep = func() { beeps++ }
	now = run(m, now, at(25, 18, 0, 3).Sub(now))
	if m.Shown != "bori-sitting" || m.Notice != "퇴근이다!" || beeps != 1 {
		t.Fatal("퇴근 알림 중에는 앉아 있다", m.Shown, m.Notice, beeps)
	}
	run(m, now, 12*time.Second)
	if m.Shown != "bori-lying" || m.StatusLine() != "오늘도 수고했어요" {
		t.Fatal("알림 뒤에는 엎드린다", m.Shown)
	}
}

func TestStroll(t *testing.T) {
	now := at(25, 9, 0, 0)
	m := NewModel("", now)
	m.Room = func() (float64, float64) { return 700, 90 }
	now = run(m, now, 4*time.Minute+6*time.Second)
	if m.Shown != "bori-walking" || m.Facing() != -1 || m.Stroll.Offset(now) > -200 {
		t.Fatal("4분 뒤 넓은 쪽으로 걷는다", m.Shown, m.Stroll)
	}
	now = run(m, now, 8*time.Second)
	if m.Facing() != 1 {
		t.Fatal("돌아올 때는 반대쪽을 본다")
	}
	now = run(m, now, 10*time.Second)
	if m.Shown != "bori-sitting" || m.Stroll != nil {
		t.Fatal("제자리로 돌아와 앉는다", m.Shown)
	}
	now = run(m, now, 3*time.Minute+42*time.Second) // 8분 6초
	if m.Shown != "bori-walking" {
		t.Fatal("8분째에 한 번 더 걷는다", m.Shown)
	}
	m.Poke()
	now = run(m, now, 2*time.Second)
	if m.Shown != "bori-sitting" {
		t.Fatal("클릭하면 멈춘다")
	}
	m.ShowCalendar, m.NoStrolls = false, true
	run(m, now, 5*time.Minute)
	if m.Shown != "bori-sitting" {
		t.Fatal("꺼 두면 걷지 않는다")
	}
}

func TestNuri(t *testing.T) {
	now := at(25, 19, 0, 0)
	m := NewModel("", now)
	m.Room = func() (float64, float64) { return 0, 700 }
	m.Select(Nuri)
	now = run(m, now, 40*time.Minute)
	if m.Shown != "nuri-sitting" {
		t.Fatal("누리는 눕지 않는다", m.Shown)
	}
	m.StartStroll()
	run(m, now, 3*time.Second)
	if m.Shown != "nuri-walking" || m.Facing() != 1 {
		t.Fatal("누리도 산책한다", m.Shown)
	}
	for _, c := range Choices {
		m.Select(c.ID)
		if _, err := resources.FS.ReadDir("Characters/" + m.Shown); err != nil {
			t.Error("그림이 없는 항목", c.ID, m.Shown)
		}
	}
}

func TestAeong(t *testing.T) {
	now := at(25, 11, 0, 0)
	m := NewModel("", now)
	m.NoStrolls = true
	m.Select(Aeong)
	for _, c := range []struct {
		wait time.Duration
		want string
	}{{time.Second, "aeong-sitting"}, {11 * time.Minute, "aeong-lying"}, {20 * time.Minute, "aeong-sleeping"}} {
		now = run(m, now, c.wait)
		if m.Shown != c.want {
			t.Fatal(c.want, m.Shown)
		}
	}
	m.Room = func() (float64, float64) { return 0, 700 }
	m.Poke()
	now = run(m, now, 3*time.Second)
	m.ShowCalendar = false
	m.StartStroll()
	run(m, now, 3*time.Second)
	if m.Shown != "aeong-walking" {
		t.Fatal("애옹이도 산책한다", m.Shown)
	}
}

func TestTimerAfterSleep(t *testing.T) {
	m := NewModel("", at(25, 9, 0, 0))
	m.StartTimer(5)
	m.Tick(at(25, 14, 0, 0))
	if m.Notice != "시간 다 됐어요!" || !m.Timer.IsZero() {
		t.Error("잠자기 뒤에도 타이머가 끝나야 한다")
	}
}

func TestSettings(t *testing.T) {
	f := filepath.Join(t.TempDir(), "a", "settings.json")
	m := NewModel(f, at(25, 9, 0, 0))
	delete(m.Schedule, 5)
	m.Schedule[1], m.Scale, m.Anchor = 990, 1.2, &[2]int{-300, 900}
	m.Select("bori-lying")
	n := NewModel(f, at(25, 9, 0, 0))
	if _, friday := n.Schedule[5]; friday || n.Schedule[1] != 990 || n.Scale != 1.2 || n.Shown != "bori-lying" || *n.Anchor != [2]int{-300, 900} {
		t.Errorf("%+v", n.Settings)
	}
	os.WriteFile(f, []byte("{broken"), 0o644)
	if n = NewModel(f, at(25, 9, 0, 0)); n.Character != Auto || len(n.Schedule) != 5 {
		t.Error("깨진 설정은 기본값으로")
	}
}

func TestRenderEveryCharacter(t *testing.T) {
	s, err := NewScene(resources.FS)
	if err != nil {
		t.Fatal(err)
	}
	m := NewModel("", at(25, 11, 1, 2))
	dirs, _ := resources.FS.ReadDir("Characters")
	if len(dirs) != 10 {
		t.Fatal("캐릭터 수", len(dirs))
	}
	for _, d := range dirs {
		c := struct{ ID string }{d.Name()}
		for _, k := range []float64{0.6, 1, 2.5} {
			if err := s.Prepare(c.ID, k); err != nil {
				t.Fatal(err)
			}
			m.ShowCalendar = !m.ShowCalendar
			solid, img := 0, s.Render(m)
			for i := 0; i < len(img.Pix); i += 4 {
				p := img.Pix[i : i+4]
				if p[0] > p[3] || p[1] > p[3] || p[2] > p[3] {
					t.Fatal("색이 알파보다 클 수 없다", c.ID, p)
				}
				if p[3] == 255 {
					solid++
				}
			}
			if share := float64(solid) / float64(img.W*img.H); share < 0.1 || share > 0.7 {
				t.Errorf("%s ×%v: 채워진 비율 %.2f", c.ID, k, share)
			}
		}
	}
}

func BenchmarkFrame(b *testing.B) {
	s, _ := NewScene(resources.FS)
	m := NewModel("", at(25, 11, 1, 2))
	for _, c := range []struct {
		name string
		k    float64
	}{{"100%", 1}, {"200%", 2}} {
		b.Run(c.name, func(b *testing.B) {
			s.Prepare("bori-lying", c.k)
			for b.Loop() {
				s.Render(m)
			}
		})
	}
}
