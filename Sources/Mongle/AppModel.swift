import AppKit
import MongleCore
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var now = Date()
    @Published var countdown: Countdown?
    @Published var showsCalendar = false
    @Published var isDragging = false
    @Published var happyUntil = Date.distantPast
    @Published var pokedAt = Date.distantPast
    @Published var notice: String?
    @Published var character: LoadedCharacter?
    /// 메뉴에서 고른 항목. 자동이면 실제로 보이는 캐릭터와 다르다.
    @Published private(set) var selection = CharacterStore.autoID
    @Published var schedule: WorkSchedule {
        didSet { defaults.set(try? JSONEncoder().encode(schedule), forKey: "schedule") }
    }
    @Published var scale: Double {
        didSet { defaults.set(scale, forKey: "scale"); onResize?() }
    }

    var onResize: (() -> Void)?
    /// 자세가 바뀔 때 화면 전환 효과를 입힌다.
    var onTransition: ((@escaping () -> Void) -> Void)?
    private var shown = ""
    /// 이 시각부터 10분이 지나면 엎드린다.
    var sittingSince = Date()
    private let defaults = UserDefaults.standard
    private var noticeUntil = Date.distantPast
    private var ticker: Timer?

    init() {
        schedule = defaults.data(forKey: "schedule")
            .flatMap { try? JSONDecoder().decode(WorkSchedule.self, from: $0) } ?? WorkSchedule()
        let saved = defaults.double(forKey: "scale")
        scale = saved == 0 ? 1 : min(1.6, max(0.6, saved))
        let choice = defaults.string(forKey: "character") ?? CharacterStore.autoID
        select(CharacterStore.choices().contains { $0.id == choice } ? choice : CharacterStore.autoID)
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    /// 다시 앉아서 10분을 새로 센다.
    func wakeUp() { sittingSince = Date() }

    func select(_ id: String) {
        wakeUp()
        selection = id
        defaults.set(id, forKey: "character")
        show(id == CharacterStore.autoID ? automaticID : id)
    }

    private var automaticID: String {
        CharacterStore.id(for: .automatic(for: schedule.status(at: now), celebrating: notice != nil,
                                          sittingFor: now.timeIntervalSince(sittingSince)))
    }

    private func show(_ id: String) {
        shown = id
        character = CharacterStore.load(id) ?? CharacterStore.load(CharacterStore.defaultID)
        onResize?()
    }

    var figure: CGSize {
        guard let s = character?.rig.size(base: 220) else { return CGSize(width: 220, height: 220) }
        return CGSize(width: s.width, height: s.height)
    }
    /// 배율 1일 때의 창 크기. 위쪽은 달력이 펼쳐질 자리다.
    var baseSize: CGSize { CGSize(width: max(240, figure.width + 20), height: figure.height + 230) }

    func poke() {
        showsCalendar.toggle()
        wakeUp()
        pokedAt = Date()
        happyUntil = max(happyUntil, Date().addingTimeInterval(2.5))
    }

    func startTimer(minutes: Int) {
        wakeUp()
        countdown = Countdown(seconds: Double(minutes) * 60, from: Date())
        showsCalendar = false
    }

    private func tick() {
        let previous = now
        now = Date()
        if notice != nil, now > noticeUntil { notice = nil }
        if let c = countdown, c.isFinished(at: now) {
            countdown = nil
            celebrate("시간 다 됐어요!")
        }
        // 앱을 켜 둔 채 퇴근시간을 지난 순간에만. 오래 잠들었다 깨면 알리지 않는다.
        if case .remaining = schedule.status(at: previous), schedule.status(at: now) == .done,
           now.timeIntervalSince(previous) < 60 {
            celebrate("퇴근이다!")
        }
        updatePose()
    }

    /// 자동일 때 자세를 맞춘다. 끌고 있는 동안에는 기다린다.
    private func updatePose() {
        guard selection == CharacterStore.autoID, !isDragging else { return }
        let id = automaticID
        guard id != shown else { return }
        shown = id
        let swap = { [weak self] in
            guard let self, self.selection == CharacterStore.autoID else { return }
            self.show(id)
        }
        if let onTransition { onTransition(swap) } else { swap() }
    }

    private func celebrate(_ text: String) {
        notice = text
        wakeUp()
        showsCalendar = false
        noticeUntil = now.addingTimeInterval(12)
        happyUntil = noticeUntil
        NSSound(named: "Glass")?.play()
    }

    var statusLine: String? {
        if let notice { return notice }
        if let countdown { return "타이머 " + Format.minutesSeconds(countdown.remaining(at: now)) }
        switch schedule.status(at: now) {
        case .dayOff: return nil
        case .remaining(let t): return "퇴근까지 " + Format.hoursMinutes(t)
        case .done: return "오늘도 수고했어요"
        }
    }
}
