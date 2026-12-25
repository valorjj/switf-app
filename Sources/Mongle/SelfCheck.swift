#if DEBUG
import AppKit
import SwiftUI

/// 개발용: swift run Mongle --selfcheck <폴더> <불러올 이미지>. 화면을 PNG로 남기고 입력을 점검한다.
@MainActor
enum SelfCheck {
    static func run(model: AppModel, panel: FloatingPanel, host: WidgetHostingView, out: URL, image: URL) async {
        func check(_ name: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", name) }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func shot(_ view: NSView, _ name: String) {
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return print("FAIL shot", name) }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name + ".png"))
        }
        func event(_ t: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(with: t, location: .init(x: 115, y: 80), modifierFlags: [], timestamp: 0,
                               windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }
        await wait(1.5)
        check("level above normal windows", panel.level.rawValue > NSWindow.Level.floating.rawValue)
        check("all spaces + fullscreen", panel.collectionBehavior.isSuperset(of: [.canJoinAllSpaces, .fullScreenAuxiliary]))
        shot(host, "1-clock")
        host.mouseDown(with: event(.leftMouseDown)); host.mouseUp(with: event(.leftMouseUp))
        await wait(0.9)
        check("click opens calendar", model.showsCalendar)
        shot(host, "2-calendar-happy")
        model.startTimer(minutes: 25)
        await wait(2.5)
        shot(host, "3-timer")
        model.countdown = .init(seconds: 0.2, from: Date())
        await wait(1.2)
        check("timer end notice", model.countdown == nil && model.notice != nil)
        shot(host, "4-finished")
        panel.setFrameOrigin(NSPoint(x: -5000, y: -5000)); panel.keepOnScreen()
        check("returns on screen", NSScreen.screens.contains { $0.frame.contains(panel.frame) })
        do {
            let id = try CharacterStore.importItem(image)
            model.select(id)
            await wait(0.5)
            check("import image", model.character?.id == id)
            shot(host, "5-imported")
            CharacterStore.remove(id)
        } catch { check("import image: \(error)", false) }
        model.select(CharacterStore.defaultID)
        let settings = NSHostingView(rootView: SettingsView(model: model, state: SettingsState()))
        settings.frame = NSRect(x: 0, y: 0, width: 400, height: 600)
        let w = NSWindow(contentRect: settings.frame, styleMask: [.titled], backing: .buffered, defer: false)
        w.contentView = settings
        await wait(0.8)
        shot(settings, "6-settings")
        NSApp.terminate(nil)
    }
}
#endif
