#if DEBUG
import AppKit
import SwiftUI

/// 개발용: swift run Bori --selfcheck <폴더> <불러올 이미지>. 화면을 PNG로 남기고 입력을 점검한다.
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
        for (id, _, removable) in CharacterStore.list() where !removable {
            model.select(id)
            await wait(0.4)
            check("\(id) fits window", panel.frame.width >= model.figure.width * model.scale && panel.frame.height >= model.figure.height * model.scale)
            shot(host, "pose-" + id)
        }
        // 자동 전환: 퇴근 전 → 퇴근 후 → 다음 날
        let saved = model.schedule, today = Calendar.current.component(.weekday, from: Date())
        await wait(max(0, model.happyUntil.timeIntervalSinceNow) + 0.6)
        model.schedule.minutes[today] = 23 * 60 + 59
        model.select(CharacterStore.autoID)
        await wait(1.8)
        let before = panel.frame
        check("auto sits before work ends", model.character?.id == "bori-sitting")
        model.schedule.minutes[today] = 0
        await wait(2)
        check("auto lies down after work", model.character?.id == "bori-lying" && panel.alphaValue == 1)
        check("lying pose on screen", NSScreen.screens.contains { $0.frame.contains(panel.frame) })
        shot(host, "auto-lying")
        model.schedule.minutes[today] = 23 * 60 + 59
        await wait(2)
        check("auto sits again in place", model.character?.id == "bori-sitting" && panel.frame == before)
        model.sittingSince = Date().addingTimeInterval(-601)
        await wait(2)
        check("lies down after 10 minutes", model.character?.id == "bori-lying")
        model.sittingSince = Date().addingTimeInterval(-1801)
        await wait(2)
        check("curls up after 30 minutes", model.character?.id == "bori-sleeping")
        model.poke()
        await wait(2)
        check("click makes it sit up", model.character?.id == "bori-sitting" && panel.frame == before)
        model.showsCalendar = false
        await wait(2.6)
        model.startStroll()
        await wait(4)
        check("walks away", model.character?.id == "bori-walking" && abs(panel.frame.midX - before.midX) > 60
            && NSScreen.screens.contains { $0.frame.contains(panel.frame) })
        shot(host, "walking")
        model.finishStrollForCheck()
        await wait(2)
        check("comes back to the same place", model.character?.id == "bori-sitting" && panel.frame == before)
        model.sittingSince = Date().addingTimeInterval(-241)
        await wait(2)
        check("strolls by itself after 4 minutes", model.stroll != nil)
        model.poke()
        await wait(2)
        check("click stops the walk", model.stroll == nil && panel.frame == before)
        model.select(CharacterStore.nuriID)
        model.sittingSince = Date().addingTimeInterval(-601)
        await wait(1.5)
        check("nuri stays sitting", model.character?.id == "nuri-sitting")
        model.startStroll()
        await wait(3)
        check("nuri walks", model.character?.id == "nuri-walking" && abs(panel.frame.midX - before.midX) > 30)
        model.finishStrollForCheck()
        await wait(1.5)
        model.select(CharacterStore.aeongID)
        model.sittingSince = Date().addingTimeInterval(-601)
        await wait(2)
        check("aeong lies down after 10 minutes", model.character?.id == "aeong-lying")
        model.sittingSince = Date().addingTimeInterval(-1801)
        await wait(2)
        check("aeong curls up after 30 minutes", model.character?.id == "aeong-sleeping")
        model.startStroll()
        await wait(3)
        check("aeong walks", model.character?.id == "aeong-walking" && abs(panel.frame.midX - before.midX) > 30)
        shot(host, "aeong-walking")
        model.finishStrollForCheck()
        await wait(1.5)
        model.schedule = saved
        model.showsCalendar = true
        model.select("bori-lying")
        await wait(0.4)
        shot(host, "pose-bori-lying-calendar")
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
