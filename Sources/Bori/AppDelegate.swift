import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = AppModel()
    private let panel = FloatingPanel()
    private var statusItem: NSStatusItem?
    private var settings: NSWindow?
    private var anchor = NSPoint.zero
    private var walker: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let host = WidgetHostingView(rootView: WidgetView(model: model))
        host.sizingOptions = []
        host.onClick = { [weak self] in self?.model.poke() }
        host.onDrag = { [weak self] active in
            guard let self else { return }
            model.isDragging = active
            if active { model.stopStroll() }
            if !active { panel.keepOnScreen(); saveAnchor(); model.wakeUp() }
        }
        host.makeMenu = { [weak self] in
            let menu = NSMenu()
            self?.fill(menu)
            return menu
        }
        panel.contentView = host
        let area = NSScreen.main?.visibleFrame ?? .zero
        anchor = UserDefaults.standard.string(forKey: "anchor").map(NSPointFromString)
            ?? NSPoint(x: area.maxX - model.baseSize.width * model.scale / 2 - 20, y: area.minY + 20)
        resize()
        panel.orderFrontRegardless()
        model.onResize = { [weak self] in self?.resize() }
        model.roomToWalk = { [weak self] in self?.roomToWalk() ?? (0, 0) }
        model.onTransition = { [weak self] change in self?.fade(change) }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "보리")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.resize() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(macDidWake),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
        #if DEBUG
        let args = CommandLine.arguments
        if args.count == 4, args[1] == "--selfcheck" {
            Task {
                await SelfCheck.run(model: model, panel: panel, host: host,
                                    out: URL(fileURLWithPath: args[2]), image: URL(fileURLWithPath: args[3]))
            }
        }
        #endif
    }

    @objc private func macDidWake() { model.wakeUp() }

    func menuNeedsUpdate(_ menu: NSMenu) { fill(menu) }

    /// 사용자가 둔 자리(아래 가운데)를 기준으로 크기를 맞춘다. 화면 끝에서 밀려나도 기준은 그대로다.
    private func resize() {
        let size = NSSize(width: model.baseSize.width * model.scale, height: model.baseSize.height * model.scale)
        let walked = (model.stroll?.offset(at: Date()) ?? 0) * model.scale
        panel.setFrame(NSRect(x: anchor.x + walked - size.width / 2, y: anchor.y, width: size.width, height: size.height), display: true)
        panel.keepOnScreen()
        if model.stroll != nil, walker == nil { startWalker() }
    }

    /// 산책하는 동안에만 창을 조금씩 옮긴다.
    private func startWalker() {
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, let s = self.model.stroll else { timer.invalidate(); self?.walker = nil; return }
                self.panel.setFrameOrigin(NSPoint(x: self.anchor.x + s.offset(at: Date()) * self.model.scale - self.panel.frame.width / 2,
                                                  y: self.panel.frame.minY))
            }
        }
        RunLoop.main.add(t, forMode: .common)
        walker = t
    }

    private func roomToWalk() -> (left: Double, right: Double) {
        guard let area = (panel.screen ?? NSScreen.main)?.visibleFrame else { return (0, 0) }
        let half = 160 * model.scale // 걷는 그림 폭의 절반보다 조금 넓게
        return ((anchor.x - area.minX - half) / model.scale, (area.maxX - anchor.x - half) / model.scale)
    }

    private func saveAnchor() {
        anchor = NSPoint(x: panel.frame.midX, y: panel.frame.minY)
        UserDefaults.standard.set(NSStringFromPoint(anchor), forKey: "anchor")
    }

    private func fade(_ change: @escaping () -> Void) {
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.35; panel.animator().alphaValue = 0 }) { [panel] in
            MainActor.assumeIsolated {
                change()
                NSAnimationContext.runAnimationGroup { $0.duration = 0.35; panel.animator().alphaValue = 1 }
            }
        }
    }

    private func fill(_ menu: NSMenu) {
        menu.removeAllItems()
        @discardableResult func add(_ title: String, to m: NSMenu, _ action: Selector, _ object: Any? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
            i.target = self
            i.representedObject = object
            m.addItem(i)
            return i
        }
        _ = add("타이머 5분", to: menu, #selector(timer(_:)), 5)
        _ = add("타이머 25분", to: menu, #selector(timer(_:)), 25)
        _ = add("타이머 직접 입력…", to: menu, #selector(customTimer))
        if model.countdown != nil { _ = add("타이머 취소", to: menu, #selector(cancelTimer)) }
        menu.addItem(.separator())
        let sub = NSMenu()
        for c in CharacterStore.choices() {
            add(c.name, to: sub, #selector(pick(_:)), c.id).state = model.selection == c.id ? .on : .off
        }
        let parent = NSMenuItem(title: "캐릭터", action: nil, keyEquivalent: "")
        parent.submenu = sub
        menu.addItem(parent)
        if CharacterStore.pet(model.selection) != nil { add("산책하기", to: menu, #selector(walkNow)) }
        add("가끔 산책하기", to: menu, #selector(toggleStrolls)).state = model.strolls ? .on : .off
        _ = add("설정…", to: menu, #selector(openSettings))
        menu.addItem(.separator())
        _ = add("보리 종료", to: menu, #selector(quit))
    }

    @objc private func timer(_ sender: NSMenuItem) {
        if let m = sender.representedObject as? Int { model.startTimer(minutes: m) }
    }
    @objc private func cancelTimer() { model.countdown = nil }
    @objc private func pick(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { model.select(id) }
    }
    @objc private func walkNow() { model.startStroll() }
    @objc private func toggleStrolls() { model.strolls.toggle() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func customTimer() {
        let alert = NSAlert()
        alert.messageText = "몇 분 뒤에 알려드릴까요?"
        alert.informativeText = "1~600 사이의 숫자를 입력하세요."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        field.stringValue = "10"
        alert.accessoryView = field
        alert.addButton(withTitle: "시작")
        alert.addButton(withTitle: "취소")
        alert.window.initialFirstResponder = field
        alert.window.level = .modalPanel
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        if let m = Int(field.stringValue.trimmingCharacters(in: .whitespaces)), (1...600).contains(m) {
            model.startTimer(minutes: m)
        } else { NSSound.beep() }
    }

    @objc private func openSettings() {
        if settings == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model, state: SettingsState())))
            w.title = "보리 설정"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            settings = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }
}
