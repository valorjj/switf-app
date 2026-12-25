import Foundation
import Testing
@testable import MongleCore

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return c
}()
private func date(_ d: Int, _ h: Int, _ m: Int) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))!
}

@Test func workStatus() {
    let s = WorkSchedule()
    #expect(s.status(at: date(25, 15, 42), calendar: cal) == .remaining(8280))
    #expect(s.status(at: date(25, 18, 0), calendar: cal) == .done)
    #expect(s.status(at: date(26, 15, 0), calendar: cal) == .dayOff)
}

@Test func automaticPose() {
    let s = WorkSchedule()
    func pose(_ d: Int, _ h: Int, _ m: Int, _ celebrating: Bool = false, sat: TimeInterval = 0) -> Pose {
        .automatic(for: s.status(at: date(d, h, m), calendar: cal), celebrating: celebrating, sittingFor: sat)
    }
    #expect(pose(25, 17, 59) == .sitting)
    #expect(pose(25, 18, 0, true) == .sitting)
    #expect(pose(25, 18, 1) == .lying)
    #expect(pose(25, 9, 0, sat: 599) == .sitting)
    #expect(pose(25, 9, 0, sat: 600) == .lying)
    #expect(pose(25, 9, 0, sat: 1799) == .lying)
    #expect(pose(25, 9, 0, sat: 1800) == .sleeping)
    #expect(pose(25, 20, 0, sat: 1800) == .sleeping)
    #expect(pose(25, 9, 0, true, sat: 9000) == .sitting)
    #expect(pose(26, 20, 0, sat: 600) == .lying) // 쉬는 날도 10분 뒤에는 눕는다
    #expect(pose(26, 20, 0) == .sitting) // 쉬는 날
    #expect(pose(28, 0, 0) == .sitting) // 다음 근무일이 되면 다시 앉는다
}

@Test func formatting() {
    #expect(Format.clock(date(25, 11, 1), calendar: cal) == "11:01")
    #expect(Format.clock(date(25, 0, 5), calendar: cal) == "00:05")
    #expect(Format.hoursMinutes(8280) == "2:18")
    #expect(Format.hoursMinutes(30) == "0:01")
    #expect(Format.minutesSeconds(1500) == "25:00")
}

@Test func countdownSurvivesSleep() {
    let now = date(25, 9, 0)
    let c = Countdown(seconds: 300, from: now)
    #expect(c.remaining(at: now.addingTimeInterval(60)) == 240)
    #expect(c.isFinished(at: now.addingTimeInterval(9000)))
    #expect(c.remaining(at: now.addingTimeInterval(9000)) == 0)
}

@Test func monthGrid() {
    let g = MonthGrid.days(for: date(25, 9, 0), calendar: cal)
    #expect(g.count == 33)
    #expect(g[1] == nil && g[2] == 1) // 2026-12-01은 화요일
}

@Test func motionRests() {
    let twitch = Motion(degrees: 10, period: 1, rest: 3)
    #expect(twitch.angle(at: 2) == 0)
    #expect(abs(twitch.angle(at: 0.2)) > 1)
    #expect(abs(Motion(degrees: 8, period: 2).angle(at: 0.5) - 8) < 0.001)
    #expect(Motion(degrees: 8, period: 0).angle(at: 1) == 0)
}

@Test func expressions() {
    let full = Rig(name: "a", parts: [Part(image: "b.png", show: [.blink]), Part(image: "h.png", show: [.happy])])
    #expect(full.expression(at: 2, happy: true) == .happy)
    #expect(full.expression(at: 0.05, happy: false) == .blink)
    #expect(full.expression(at: 2, happy: false) == .normal)
    #expect(Rig(name: "a", parts: [Part(image: "x.png")]).expression(at: 0, happy: true) == .normal)
}

@Test func gait() {
    let hip = Motion(degrees: 10, period: 1, gait: .hip), knee = Motion(degrees: 30, period: 1, gait: .knee)
    #expect(abs(hip.angle(at: 0) + 10) < 0.001) // 발을 앞에 딛고
    #expect(abs(hip.angle(at: 0.65) - 10) < 0.001) // 뒤로 밀고
    #expect(abs(hip.angle(at: 0.9999) + 10) < 0.01) // 다시 앞으로
    #expect(knee.angle(at: 0.3) == 0) // 딛는 동안은 펴고
    #expect(abs(knee.angle(at: 0.825) - 30) < 0.001) // 옮길 때 굽힌다
}

@Test func stroll() {
    let t = date(25, 9, 0)
    #expect(Stroll(start: t, left: 50, right: 79) == nil)
    let s = Stroll(start: t, left: 900, right: 100)!
    #expect(s.direction == -1 && s.distance == 480)
    #expect(s.offset(at: t.addingTimeInterval(-1)) == 0)
    #expect(s.offset(at: t.addingTimeInterval(5)) == -240 && s.facing(at: t.addingTimeInterval(5)) == -1)
    #expect(s.offset(at: t.addingTimeInterval(10.5)) == -480) // 멈춰서 돌아선다
    #expect(abs(s.walkTime(at: t.addingTimeInterval(10.5)) - 10) < 0.001)
    #expect(abs(s.offset(at: t.addingTimeInterval(16.1)) + 240) < 0.001 && s.facing(at: t.addingTimeInterval(16.1)) == 1)
    #expect(s.isFinished(at: t.addingTimeInterval(21.2)) && s.offset(at: t.addingTimeInterval(21.2)) == 0)
}

@Test func rigSize() {
    var rig = Rig(name: "a", parts: [Part(image: "x.png")])
    #expect(rig.size(base: 220) == (220, 220))
    rig.scale = 1.5; rig.top = 0.5
    #expect(rig.size(base: 220) == (330, 165))
    rig.scale = 99; rig.top = 3
    #expect(rig.size(base: 100).width == 200 && rig.size(base: 100).height > 0)
}

@Test func rigLoading() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    #expect(throws: RigError.missingRig) { try Rig.load(from: dir) }
    func write(_ image: String) throws {
        try JSONEncoder().encode(Rig(name: "t", parts: [Part(image: image)]))
            .write(to: dir.appendingPathComponent("rig.json"))
    }
    try write("none.png")
    #expect(throws: RigError.badPart("none.png")) { try Rig.load(from: dir) }
    try write("../x.png")
    #expect(throws: RigError.badPart("../x.png")) { try Rig.load(from: dir) }
    try Data([1]).write(to: dir.appendingPathComponent("ok.png"))
    try write("ok.png")
    #expect(try Rig.load(from: dir).name == "t")
    try JSONEncoder().encode(Rig(name: "t", parts: [Part(image: "ok.png", joint: "head")]))
        .write(to: dir.appendingPathComponent("rig.json"))
    #expect(throws: RigError.badJoint("head")) { try Rig.load(from: dir) }
}
