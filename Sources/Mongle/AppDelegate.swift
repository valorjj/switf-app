import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = AppModel()
    private let panel = FloatingPanel()
    private var statusItem: NSStatusItem?
    private var settings: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let host = WidgetHostingView(rootView: WidgetView(model: model))
        host.sizingOptions = []
        host.onClick = { [weak self] in self?.model.poke() }
        host.onDrag = { [weak self] active in
            guard let self else { return }
            model.isDragging = active
            if !active { panel.keepOnScreen(); savePosition() }
        }
        host.makeMenu = { [weak self] in
            let menu = NSMenu()
            self?.fill(menu)
            return menu
        }
        panel.contentView = host
        resize()
        let area = NSScreen.main?.visibleFrame ?? .zero
        let saved = UserDefaults.standard.string(forKey: "position").map(NSPointFromString)
        panel.setFrameOrigin(saved ?? NSPoint(x: area.maxX - panel.frame.width - 20, y: area.minY + 20))
        panel.keepOnScreen()
        panel.orderFrontRegardless()
        model.onResize = { [weak self] in self?.resize() }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "몽글")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.panel.keepOnScreen() }
        }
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

    func menuNeedsUpdate(_ menu: NSMenu) { fill(menu) }

    private func resize() {
        let size = NSSize(width: WidgetView.baseSize.width * model.scale, height: WidgetView.baseSize.height * model.scale)
        let old = panel.frame
        panel.setFrame(NSRect(x: old.midX - size.width / 2, y: old.minY, width: size.width, height: size.height), display: true)
        if panel.isVisible { panel.keepOnScreen(); savePosition() }
    }

    private func savePosition() {
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: "position")
    }

    private func fill(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, to m: NSMenu, _ action: Selector, _ object: Any? = nil) -> NSMenuItem {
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
        for c in CharacterStore.list() {
            add(c.name, to: sub, #selector(pick(_:)), c.id).state = model.character?.id == c.id ? .on : .off
        }
        let parent = NSMenuItem(title: "캐릭터", action: nil, keyEquivalent: "")
        parent.submenu = sub
        menu.addItem(parent)
        _ = add("설정…", to: menu, #selector(openSettings))
        menu.addItem(.separator())
        _ = add("몽글 종료", to: menu, #selector(quit))
    }

    @objc private func timer(_ sender: NSMenuItem) {
        if let m = sender.representedObject as? Int { model.startTimer(minutes: m) }
    }
    @objc private func cancelTimer() { model.countdown = nil }
    @objc private func pick(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { model.select(id) }
    }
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
            w.title = "몽글 설정"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            settings = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }
}
