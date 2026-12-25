import AppKit
import BoriCore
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
    /// 산책할 수 있는 왼쪽·오른쪽 여유(배율 1 기준)
    var roomToWalk: () -> (left: Double, right: Double) = { (0, 0) }
    @Published private(set) var stroll: Stroll?
    @Published var strolls: Bool { didSet { defaults.set(!strolls, forKey: "noStrolls") } }
    private var nextStroll = Stroll.interval
    private var lastFacing = 1.0
    private var lastWalk = 0.0
    private var shown = ""
    /// 이 시각부터 10분이 지나면 엎드린다.
    var sittingSince = Date()
    private let defaults = UserDefaults.standard
    private var noticeUntil = Date.distantPast
    private var ticker: Timer?

    init() {
        schedule = defaults.data(forKey: "schedule")
            .flatMap { try? JSONDecoder().decode(WorkSchedule.self, from: $0) } ?? WorkSchedule()
        strolls = !defaults.bool(forKey: "noStrolls")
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
    func wakeUp() {
        sittingSince = Date()
        nextStroll = Stroll.interval
        stopStroll()
    }

    func startStroll() {
        wakeUp()
        showsCalendar = false
        beginStroll()
    }

    private func beginStroll() {
        guard CharacterStore.pet(selection) != nil else { return }
        let room = roomToWalk()
        // 자세가 바뀌며 나타난 뒤에 걷기 시작한다
        stroll = Stroll(start: Date().addingTimeInterval(0.5), left: room.left, right: room.right)
    }

    func stopStroll() {
        if let s = stroll { (lastFacing, lastWalk) = (s.facing(at: Date()) < 0 ? -1 : 1, s.walkTime(at: Date())) }
        stroll = nil
    }

    /// 걸음 동작의 시간. 서 있으면 멈춘다.
    func walkTime(at date: Date) -> Double { stroll?.walkTime(at: date) ?? lastWalk }

    /// 걷는 그림이 바라보는 쪽. 다른 자세는 언제나 원래 방향이다.
    func facing(at date: Date) -> Double {
        CharacterStore.isWalking(character?.id) ? stroll?.facing(at: date) ?? lastFacing : 1
    }

    func select(_ id: String) {
        wakeUp()
        selection = id
        defaults.set(id, forKey: "character")
        show(wantedID)
    }

    private var wantedID: String {
        if stroll != nil, let id = CharacterStore.walkingID(selection) { return id }
        if !CharacterStore.isAuto(selection) { return selection }
        return CharacterStore.id(for: .automatic(for: schedule.status(at: now), celebrating: notice != nil,
                                          sittingFor: now.timeIntervalSince(sittingSince)), of: selection)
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
        updateStroll()
        updatePose()
    }

    private func updateStroll() {
        if let s = stroll, s.isFinished(at: now) { stopStroll() }
        let sat = now.timeIntervalSince(sittingSince)
        guard strolls, stroll == nil, CharacterStore.isAuto(selection), sat >= nextStroll, sat < Pose.restAfter,
              schedule.status(at: now) != .done, notice == nil, !showsCalendar, !isDragging else { return }
        nextStroll += Stroll.interval
        beginStroll()
    }

    /// 자세를 맞춘다. 끌고 있는 동안에는 기다린다.
    private func updatePose() {
        guard !isDragging else { return }
        let id = wantedID
        guard id != shown else { return }
        shown = id
        let swap = { [weak self] in
            guard let self else { return }
            self.show(self.wantedID)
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

#if DEBUG
extension AppModel {
    func finishStrollForCheck() { stopStroll() }
}
#endif
