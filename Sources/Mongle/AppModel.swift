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
    @Published var schedule: WorkSchedule {
        didSet { defaults.set(try? JSONEncoder().encode(schedule), forKey: "schedule") }
    }
    @Published var scale: Double {
        didSet { defaults.set(scale, forKey: "scale"); onResize?() }
    }

    var onResize: (() -> Void)?
    private let defaults = UserDefaults.standard
    private var noticeUntil = Date.distantPast
    private var ticker: Timer?

    init() {
        schedule = defaults.data(forKey: "schedule")
            .flatMap { try? JSONDecoder().decode(WorkSchedule.self, from: $0) } ?? WorkSchedule()
        let saved = defaults.double(forKey: "scale")
        scale = saved == 0 ? 1 : min(1.6, max(0.6, saved))
        select(defaults.string(forKey: "character") ?? CharacterStore.defaultID)
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    func select(_ id: String) {
        character = CharacterStore.load(id) ?? CharacterStore.load(CharacterStore.defaultID)
        defaults.set(character?.id, forKey: "character")
    }

    func poke() {
        showsCalendar.toggle()
        pokedAt = Date()
        happyUntil = max(happyUntil, Date().addingTimeInterval(2.5))
    }

    func startTimer(minutes: Int) {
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
    }

    private func celebrate(_ text: String) {
        notice = text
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
