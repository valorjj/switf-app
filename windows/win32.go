//go:build windows

package main

import (
	"syscall"
	"unsafe"
)

var (
	user32   = syscall.NewLazyDLL("user32.dll")
	gdi32    = syscall.NewLazyDLL("gdi32.dll")
	shell32  = syscall.NewLazyDLL("shell32.dll")
	shcore   = syscall.NewLazyDLL("shcore.dll")
	kernel32 = syscall.NewLazyDLL("kernel32.dll")

	pRegisterClassEx     = user32.NewProc("RegisterClassExW")
	pCreateWindowEx      = user32.NewProc("CreateWindowExW")
	pDefWindowProc       = user32.NewProc("DefWindowProcW")
	pDestroyWindow       = user32.NewProc("DestroyWindow")
	pShowWindow          = user32.NewProc("ShowWindow")
	pSetWindowPos        = user32.NewProc("SetWindowPos")
	pGetWindowLongPtr    = user32.NewProc("GetWindowLongPtrW")
	pGetWindowRect       = user32.NewProc("GetWindowRect")
	pUpdateLayeredWindow = user32.NewProc("UpdateLayeredWindow")
	pGetMessage          = user32.NewProc("GetMessageW")
	pTranslateMessage    = user32.NewProc("TranslateMessage")
	pDispatchMessage     = user32.NewProc("DispatchMessageW")
	pPostQuitMessage     = user32.NewProc("PostQuitMessage")
	pSendMessage         = user32.NewProc("SendMessageW")
	pSetTimer            = user32.NewProc("SetTimer")
	pSetCapture          = user32.NewProc("SetCapture")
	pReleaseCapture      = user32.NewProc("ReleaseCapture")
	pGetCursorPos        = user32.NewProc("GetCursorPos")
	pLoadCursor          = user32.NewProc("LoadCursorW")
	pLoadImage           = user32.NewProc("LoadImageW")
	pLoadIcon            = user32.NewProc("LoadIconW")
	pMonitorFromRect     = user32.NewProc("MonitorFromRect")
	pGetMonitorInfo      = user32.NewProc("GetMonitorInfoW")
	pCreatePopupMenu     = user32.NewProc("CreatePopupMenu")
	pAppendMenu          = user32.NewProc("AppendMenuW")
	pTrackPopupMenu      = user32.NewProc("TrackPopupMenu")
	pDestroyMenu         = user32.NewProc("DestroyMenu")
	pSetForegroundWindow = user32.NewProc("SetForegroundWindow")
	pMessageBeep         = user32.NewProc("MessageBeep")
	pMessageBox          = user32.NewProc("MessageBoxW")
	pRegisterMessage     = user32.NewProc("RegisterWindowMessageW")
	pSetDpiContext       = user32.NewProc("SetProcessDpiAwarenessContext")
	pSetDPIAware         = user32.NewProc("SetProcessDPIAware")
	pGetDpiForMonitor    = shcore.NewProc("GetDpiForMonitor")
	pCreateCompatibleDC  = gdi32.NewProc("CreateCompatibleDC")
	pCreateDIBSection    = gdi32.NewProc("CreateDIBSection")
	pSelectObject        = gdi32.NewProc("SelectObject")
	pDeleteObject        = gdi32.NewProc("DeleteObject")
	pShellNotifyIcon     = shell32.NewProc("Shell_NotifyIconW")
	pCreateMutex         = kernel32.NewProc("CreateMutexW")
	pGetModuleHandle     = kernel32.NewProc("GetModuleHandleW")
)

const (
	wmDestroy       = 0x0002
	wmSettingChange = 0x001A
	wmDisplayChange = 0x007E
	wmTimer         = 0x0113
	wmMouseMove     = 0x0200
	wmLButtonDown   = 0x0201
	wmLButtonUp     = 0x0202
	wmRButtonUp     = 0x0205
	wmCaptureChange = 0x0215
	wmPowerChange   = 0x0218
	wmDpiChanged    = 0x02E0
	wmTray          = 0x8001

	exTopmost    = 0x00000008
	exToolWindow = 0x00000080
	exLayered    = 0x00080000
	exNoActivate = 0x08000000
	wsPopup      = 0x80000000
)

type point struct{ x, y int32 }
type size struct{ w, h int32 }
type rect struct{ left, top, right, bottom int32 }

type wndClass struct {
	size, style                  uint32
	proc                         uintptr
	clsExtra, wndExtra           int32
	instance, icon, cursor, back uintptr
	menu, name                   *uint16
	smallIcon                    uintptr
}

type message struct {
	hwnd           uintptr
	id             uint32
	wParam, lParam uintptr
	time           uint32
	pt             point
	private        uint32
}

type monitorInfo struct {
	size          uint32
	monitor, work rect
	flags         uint32
}

type bitmapInfo struct {
	size          uint32
	width, height int32
	planes, bits  uint16
	compression   uint32
	imageSize     uint32
	xppm, yppm    int32
	used, needed  uint32
	colors        [1]uint32
}

type trayIcon struct {
	size                uint32
	hwnd                uintptr
	id, flags, callback uint32
	icon                uintptr
	tip                 [128]uint16
	state, stateMask    uint32
	info                [256]uint16
	version             uint32
	infoTitle           [64]uint16
	infoFlags           uint32
	guid                [16]byte
	balloon             uintptr
}

var texts = map[string]*uint16{}

// wide는 윈도우 문자열 주소다. 호출이 끝나기 전에 회수되지 않도록 계속 붙잡아 둔다(종류가 몇십 개뿐이다).
func wide(s string) uintptr {
	p, ok := texts[s]
	if !ok {
		p, _ = syscall.UTF16PtrFromString(s)
		texts[s] = p
	}
	return uintptr(unsafe.Pointer(p))
}

func fatal(text string) {
	pMessageBox.Call(0, wide(text), wide("보리"), 0x10)
}

// surface는 투명도를 가진 창 그림이다.
type surface struct {
	dc, bitmap uintptr
	pix        []byte
	w, h       int
}

func (s *surface) resize(w, h int) bool {
	if s.w == w && s.h == h {
		return true
	}
	if s.dc == 0 {
		s.dc, _, _ = pCreateCompatibleDC.Call(0)
	}
	info := bitmapInfo{size: 40, width: int32(w), height: -int32(h), planes: 1, bits: 32}
	var bits unsafe.Pointer
	bitmap, _, _ := pCreateDIBSection.Call(s.dc, uintptr(unsafe.Pointer(&info)), 0, uintptr(unsafe.Pointer(&bits)), 0, 0)
	if bitmap == 0 {
		return false
	}
	pSelectObject.Call(s.dc, bitmap)
	if s.bitmap != 0 {
		pDeleteObject.Call(s.bitmap)
	}
	s.bitmap, s.pix, s.w, s.h = bitmap, unsafe.Slice((*byte)(bits), w*h*4), w, h
	return true
}
