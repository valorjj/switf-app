//go:build windows

// 몽글 윈도우 버전. 그림과 규칙은 app 패키지에 있고, 여기서는 창과 메뉴만 다룬다.
package main

import (
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"syscall"
	"time"
	"unsafe"

	resources "mongle/Resources"
	"mongle/windows/app"
)

type window struct {
	hwnd    uintptr
	model   *app.Model
	scene   *app.Scene
	surface surface
	anchor  point // 아래 가운데
	pos     point
	dpi     float64
	pressed bool
	grab    point
	start   point
	icon    uintptr
	taskbar uint32
	raised  time.Time
}

var win window

func main() {
	runtime.LockOSThread() // 창 메시지는 만든 스레드로만 온다
	if pSetDpiContext.Find() != nil {
		pSetDPIAware.Call()
	} else {
		pSetDpiContext.Call(^uintptr(3)) // 모니터마다 선명하게(Per Monitor V2)
	}
	check := len(os.Args) == 3 && os.Args[1] == "--selfcheck"
	file := ""
	if !check {
		if _, _, err := pCreateMutex.Call(0, 0, wide("MongleSingleInstance")); err == syscall.ERROR_ALREADY_EXISTS {
			return
		}
		if dir, err := os.UserConfigDir(); err == nil {
			file = filepath.Join(dir, "Mongle", "settings.json")
		}
	}
	scene, err := app.NewScene(resources.FS)
	if err != nil {
		fatal(err.Error())
		os.Exit(1)
	}
	win.scene, win.model = scene, app.NewModel(file, time.Now())
	win.model.Room = win.room
	win.model.Beep = func() { pMessageBeep.Call(0x40) }
	if err := win.open(); err != nil {
		fatal(err.Error())
		os.Exit(1)
	}
	if check {
		os.Exit(selfCheck(os.Args[2]))
	}
	win.tray(0)
	var m message
	for {
		if r, _, _ := pGetMessage.Call(uintptr(unsafe.Pointer(&m)), 0, 0, 0); int32(r) <= 0 {
			break
		}
		pTranslateMessage.Call(uintptr(unsafe.Pointer(&m)))
		pDispatchMessage.Call(uintptr(unsafe.Pointer(&m)))
	}
	win.tray(2)
}

func (w *window) open() error {
	instance, _, _ := pGetModuleHandle.Call(0)
	w.icon, _, _ = pLoadImage.Call(instance, 1, 1, 0, 0, 0x40)
	if w.icon == 0 {
		w.icon, _, _ = pLoadIcon.Call(0, 32512)
	}
	cursor, _, _ := pLoadCursor.Call(0, 32649) // 손 모양
	name, _ := syscall.UTF16PtrFromString("Mongle")
	class := wndClass{proc: syscall.NewCallback(proc), instance: instance, icon: w.icon, cursor: cursor, name: name}
	class.size = uint32(unsafe.Sizeof(class))
	if r, _, err := pRegisterClassEx.Call(uintptr(unsafe.Pointer(&class))); r == 0 {
		return fmt.Errorf("창을 준비하지 못했습니다: %w", err)
	}
	id, _, _ := pRegisterMessage.Call(wide("TaskbarCreated"))
	w.taskbar = uint32(id)

	hwnd, _, err := pCreateWindowEx.Call(exLayered|exTopmost|exToolWindow|exNoActivate, uintptr(unsafe.Pointer(name)), wide("몽글"),
		wsPopup, 0, 0, 1, 1, 0, 0, instance, 0)
	if hwnd == 0 {
		return fmt.Errorf("창을 만들지 못했습니다: %w", err)
	}
	w.hwnd = hwnd
	if a := w.model.Anchor; a != nil {
		w.anchor = point{int32(a[0]), int32(a[1])}
	} else {
		work, dpi := w.monitor(rect{0, 0, 1, 1})
		w.anchor = point{work.right - int32(150*dpi), work.bottom - int32(12*dpi)}
	}
	if err := w.layout(); err != nil {
		return err
	}
	w.paint()
	pShowWindow.Call(hwnd, 8) // 포커스를 빼앗지 않고 보이기
	pSetTimer.Call(hwnd, 1, 42, 0)
	return nil
}

// monitor는 r과 가장 가까운 모니터의 작업 영역과 배율이다.
func (w *window) monitor(r rect) (rect, float64) {
	h, _, _ := pMonitorFromRect.Call(uintptr(unsafe.Pointer(&r)), 2)
	info := monitorInfo{}
	info.size = uint32(unsafe.Sizeof(info))
	pGetMonitorInfo.Call(h, uintptr(unsafe.Pointer(&info)))
	x, y := uint32(96), uint32(96)
	if pGetDpiForMonitor.Find() == nil {
		pGetDpiForMonitor.Call(h, 0, uintptr(unsafe.Pointer(&x)), uintptr(unsafe.Pointer(&y)))
	}
	return info.work, float64(x) / 96
}

// layout은 기준점에 맞춰 크기와 위치를 정하고 화면 밖으로 나가지 않게 한다.
func (w *window) layout() error {
	area, dpi := w.monitor(rect{w.anchor.x - 1, w.anchor.y - 2, w.anchor.x + 1, w.anchor.y})
	w.dpi = dpi
	if err := w.scene.Prepare(w.model.Shown, dpi*w.model.Scale); err != nil {
		return err
	}
	cw, ch := w.scene.Size()
	walked := int32(0)
	if s := w.model.Stroll; s != nil {
		walked = int32(s.Offset(w.model.Now) * dpi * w.model.Scale)
	}
	w.pos = point{
		max(area.left, min(w.anchor.x+walked-int32(cw/2), area.right-int32(cw))),
		max(area.top, min(w.anchor.y-int32(ch), area.bottom-int32(ch))),
	}
	return nil
}

func (w *window) paint() bool {
	c := w.scene.Render(w.model)
	if !w.surface.resize(c.W, c.H) {
		return false
	}
	d := w.surface.pix
	for i := 0; i+3 < len(c.Pix); i += 4 { // 윈도우는 BGRA 순서
		d[i], d[i+1], d[i+2], d[i+3] = c.Pix[i+2], c.Pix[i+1], c.Pix[i], c.Pix[i+3]
	}
	sz, origin := size{int32(c.W), int32(c.H)}, point{}
	blend := [4]byte{0, 0, byte(w.model.Opacity() * 255), 1}
	r, _, _ := pUpdateLayeredWindow.Call(w.hwnd, 0, uintptr(unsafe.Pointer(&w.pos)), uintptr(unsafe.Pointer(&sz)), w.surface.dc,
		uintptr(unsafe.Pointer(&origin)), 0, uintptr(unsafe.Pointer(&blend)), 2)
	return r != 0
}

func (w *window) frame() {
	now := time.Now()
	if w.model.Tick(now) || w.model.Stroll != nil && w.model.Shown == app.Walking {
		w.layout()
	}
	if now.Sub(w.raised) > 2*time.Second { // 다른 '항상 위' 창에 덮이지 않게
		w.raised = now
		pSetWindowPos.Call(w.hwnd, ^uintptr(0), 0, 0, 0, 0, 0x0001|0x0002|0x0010)
	}
	w.paint()
}

// room은 산책할 수 있는 왼쪽·오른쪽 여유다(배율 1 기준).
func (w *window) room() (left, right float64) {
	area, dpi := w.monitor(rect{w.anchor.x - 1, w.anchor.y - 2, w.anchor.x + 1, w.anchor.y})
	k := dpi * w.model.Scale
	return float64(w.anchor.x-area.left)/k - 160, float64(area.right-w.anchor.x)/k - 160
}

func cursor() (p point) {
	pGetCursorPos.Call(uintptr(unsafe.Pointer(&p)))
	return
}

func (w *window) release(click bool) {
	if !w.pressed {
		return
	}
	w.pressed = false
	pReleaseCapture.Call()
	if !w.model.Dragging {
		if click {
			w.model.Poke()
		}
		return
	}
	w.model.Dragging = false
	cw, ch := w.scene.Size()
	w.anchor = point{w.pos.x + int32(cw/2), w.pos.y + int32(ch)}
	w.layout()
	cw, ch = w.scene.Size()
	w.anchor = point{w.pos.x + int32(cw/2), w.pos.y + int32(ch)}
	w.model.Anchor = &[2]int{int(w.anchor.x), int(w.anchor.y)}
	w.model.WakeUp()
	w.model.Save()
}

func proc(hwnd, msg, wParam, lParam uintptr) uintptr {
	w := &win
	switch uint32(msg) {
	case wmTimer:
		w.frame()
		return 0
	case wmLButtonDown:
		w.pressed, w.grab, w.start = true, cursor(), w.pos
		pSetCapture.Call(hwnd)
		return 0
	case wmMouseMove:
		if w.pressed {
			p := cursor()
			dx, dy := p.x-w.grab.x, p.y-w.grab.y
			if !w.model.Dragging && dx*dx+dy*dy > 25 {
				w.model.Dragging = true
				w.model.StopStroll()
			}
			if w.model.Dragging {
				w.pos = point{w.start.x + dx, w.start.y + dy}
				w.paint()
			}
		}
		return 0
	case wmLButtonUp:
		w.release(true)
		return 0
	case wmCaptureChange:
		w.release(false)
		return 0
	case wmRButtonUp:
		w.menu()
		return 0
	case wmTray:
		if e := uint32(lParam) & 0xffff; e == wmRButtonUp || e == wmLButtonUp {
			w.menu()
		}
		return 0
	case wmPowerChange:
		if wParam == 0x12 { // 잠자기에서 깨어남
			w.model.WakeUp()
		}
		return 1
	case wmDisplayChange, wmSettingChange, wmDpiChanged:
		if w.hwnd != 0 && !w.model.Dragging {
			w.layout()
		}
		return 0
	case wmDestroy:
		pPostQuitMessage.Call(0)
		return 0
	}
	if w.taskbar != 0 && uint32(msg) == w.taskbar { // 탐색기가 다시 시작됨
		w.tray(0)
		return 0
	}
	r, _, _ := pDefWindowProc.Call(hwnd, msg, wParam, lParam)
	return r
}

func (w *window) tray(action uintptr) {
	t := trayIcon{hwnd: w.hwnd, id: 1, flags: 1 | 2 | 4, callback: wmTray, icon: w.icon}
	t.size = uint32(unsafe.Sizeof(t))
	copy(t.tip[:], syscall.StringToUTF16("몽글"))
	pShellNotifyIcon.Call(action, uintptr(unsafe.Pointer(&t)))
}

// menu는 우클릭 메뉴를 만들고 고른 일을 한다.
func (w *window) menu() {
	m := w.model
	actions := []func(){nil}
	add := func(menu uintptr, title string, checked bool, do func()) {
		flags := uintptr(0)
		if checked {
			flags = 8
		}
		actions = append(actions, do)
		pAppendMenu.Call(menu, flags, uintptr(len(actions)-1), wide(title))
	}
	line := func(menu uintptr) { pAppendMenu.Call(menu, 0x800, 0, 0) }
	sub := func(parent uintptr, title string) uintptr {
		s, _, _ := pCreatePopupMenu.Call()
		pAppendMenu.Call(parent, 0x10, s, wide(title))
		return s
	}
	root, _, _ := pCreatePopupMenu.Call()

	timers := sub(root, "타이머")
	for _, n := range []int{5, 10, 15, 25, 30, 45, 60, 90} {
		add(timers, fmt.Sprintf("%d분", n), false, func() { m.StartTimer(n) })
	}
	if !m.Timer.IsZero() {
		line(timers)
		add(timers, "타이머 취소", false, func() { m.Timer = time.Time{} })
	}

	off := sub(root, "퇴근시간")
	times := func(parent uintptr, title string, days ...int) {
		s := sub(parent, title)
		same := func(v int) bool {
			for _, d := range days {
				if got, ok := m.Schedule[d]; !ok && v >= 0 || ok && got != v {
					return false
				}
			}
			return true
		}
		set := func(v int) func() {
			return func() {
				for _, d := range days {
					if v < 0 {
						delete(m.Schedule, d)
					} else {
						m.Schedule[d] = v
					}
				}
				m.Save()
			}
		}
		add(s, "쉬는 날", same(-1), set(-1))
		for v := 15 * 60; v <= 22*60; v += 30 {
			add(s, fmt.Sprintf("%02d:%02d", v/60, v%60), same(v), set(v))
		}
	}
	times(off, "평일 모두", 1, 2, 3, 4, 5)
	line(off)
	for i, d := range []string{"월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일"} {
		times(off, d, (i+1)%7)
	}

	add(root, "산책하기", false, m.StartStroll)
	add(root, "가끔 산책하기", !m.NoStrolls, func() { m.NoStrolls = !m.NoStrolls; m.Save() })
	characters := sub(root, "캐릭터")
	for _, c := range app.Choices {
		add(characters, c.Name, m.Character == c.ID, func() { m.Select(c.ID); w.layout() })
	}
	sizes := sub(root, "크기")
	for n := 60; n <= 160; n += 20 {
		add(sizes, fmt.Sprintf("%d%%", n), int(m.Scale*100+0.5) == n, func() { m.Scale = float64(n) / 100; m.Save(); w.layout() })
	}
	line(root)
	add(root, "몽글 종료", false, func() { pDestroyWindow.Call(w.hwnd) })

	p := cursor()
	pSetForegroundWindow.Call(w.hwnd) // 바깥을 눌렀을 때 메뉴가 닫히게
	picked, _, _ := pTrackPopupMenu.Call(root, 0x100|0x2, uintptr(p.x), uintptr(p.y), 0, w.hwnd, 0)
	pDestroyMenu.Call(root)
	if picked > 0 && int(picked) < len(actions) {
		actions[picked]()
	}
}
