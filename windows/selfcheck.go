//go:build windows

package main

import (
	"fmt"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"time"
	"unsafe"

	"bori/windows/app"
)

// selfCheck는 실제 윈도우에서 창을 띄워 점검하고 결과를 폴더에 남긴다. 실패 수를 돌려준다.
func selfCheck(dir string) int {
	w, failed := &win, 0
	var log strings.Builder
	check := func(name string, ok bool) {
		state := "PASS"
		if !ok {
			state = "FAIL"
			failed++
		}
		fmt.Fprintln(&log, state, name)
	}
	send := func(msg uintptr) { pSendMessage.Call(w.hwnd, msg, 0, 0) }
	run := func(d time.Duration) {
		for end := time.Now().Add(d); time.Now().Before(end); time.Sleep(20 * time.Millisecond) {
			send(wmTimer)
		}
	}
	shot := func(name string) {
		if f, err := os.Create(filepath.Join(dir, name+".png")); err == nil {
			png.Encode(f, w.scene.Render(w.model).Image())
			f.Close()
		}
	}
	bounds := func() (r rect) {
		pGetWindowRect.Call(w.hwnd, uintptr(unsafe.Pointer(&r)))
		return
	}
	onScreen := func() bool {
		r := bounds()
		a, _ := w.monitor(r)
		return r.left >= a.left && r.top >= a.top && r.right <= a.right && r.bottom <= a.bottom
	}
	style, _, _ := pGetWindowLongPtr.Call(w.hwnd, ^uintptr(19))
	check("always on top", style&exTopmost != 0)
	check("transparent, not in taskbar", style&exLayered != 0 && style&exToolWindow != 0)
	check("icon in exe", w.icon != 0)
	check("paints", w.paint())
	run(300 * time.Millisecond)
	check("on screen", onScreen())
	shot("1-sitting")

	send(wmLButtonDown)
	send(wmLButtonUp)
	check("click opens calendar", w.model.ShowCalendar)
	run(900 * time.Millisecond)
	shot("2-calendar")

	before := bounds()
	w.model.Schedule[int(time.Now().Weekday())] = 23*60 + 59
	w.model.WakeUp()
	run(time.Second)
	w.model.SittingSince = time.Now().Add(-601 * time.Second)
	run(1200 * time.Millisecond)
	check("lies down after 10 minutes", w.model.Shown == "bori-lying" && onScreen())
	shot("3-lying")
	w.model.SittingSince = time.Now().Add(-1801 * time.Second)
	run(1200 * time.Millisecond)
	check("curls up after 30 minutes", w.model.Shown == "bori-sleeping" && onScreen())
	shot("3-sleeping")
	send(wmLButtonDown)
	send(wmLButtonUp)
	run(1200 * time.Millisecond)
	check("sits up in the same place", w.model.Shown == "bori-sitting" && bounds() == before)

	w.model.ShowCalendar = false
	run(1500 * time.Millisecond)
	w.model.StartStroll()
	run(4 * time.Second)
	moved := bounds().left - before.left
	check("walks away", w.model.Shown == "bori-walking" && (moved > 40 || moved < -40) && onScreen())
	shot("4-walking")
	w.model.StopStroll()
	run(1200 * time.Millisecond)
	check("comes back to the same place", w.model.Shown == "bori-sitting" && bounds() == before)

	w.model.Select(app.Nuri)
	w.layout()
	w.model.SittingSince = time.Now().Add(-601 * time.Second)
	run(time.Second)
	check("nuri stays sitting", w.model.Shown == "nuri-sitting" && onScreen())
	shot("5-nuri")
	w.model.StartStroll()
	run(3 * time.Second)
	check("nuri walks", w.model.Shown == "nuri-walking" && onScreen())
	shot("5-nuri-walking")
	w.model.Select(app.Aeong)
	w.layout()
	w.model.SittingSince = time.Now().Add(-601 * time.Second)
	run(1500 * time.Millisecond)
	check("aeong lies down after 10 minutes", w.model.Shown == "aeong-lying" && onScreen())
	shot("6-aeong-lying")
	w.model.SittingSince = time.Now().Add(-1801 * time.Second)
	run(1500 * time.Millisecond)
	check("aeong curls up after 30 minutes", w.model.Shown == "aeong-sleeping" && onScreen())
	shot("6-aeong-sleeping")
	w.model.StartStroll()
	run(3 * time.Second)
	check("aeong walks", w.model.Shown == "aeong-walking" && onScreen())
	shot("6-aeong-walking")
	w.model.Select(app.Auto)
	w.layout()

	w.anchor = point{-90000, -90000}
	check("returns on screen", w.layout() == nil && w.paint() && onScreen())
	w.model.Timer = time.Now().Add(100 * time.Millisecond)
	run(400 * time.Millisecond)
	check("timer notice", w.model.Notice != "")
	shot("4-notice")
	os.WriteFile(filepath.Join(dir, "result.txt"), []byte(log.String()), 0o644)
	return failed
}
