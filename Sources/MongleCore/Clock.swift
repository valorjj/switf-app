import Foundation

public enum WorkStatus: Equatable {
    case dayOff
    case remaining(TimeInterval)
    case done
}

/// 요일(1=일 … 7=토)별 퇴근 시각. 값은 자정부터의 분.
public struct WorkSchedule: Codable, Equatable {
    public var minutes: [Int: Int]

    public init(minutes: [Int: Int] = [2: 1080, 3: 1080, 4: 1080, 5: 1080, 6: 1080]) {
        self.minutes = minutes
    }

    public func status(at now: Date, calendar: Calendar = .current) -> WorkStatus {
        guard let m = minutes[calendar.component(.weekday, from: now)],
              let end = calendar.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: now)
        else { return .dayOff }
        return now < end ? .remaining(end.timeIntervalSince(now)) : .done
    }
}

public enum Pose: Equatable {
    case sitting, lying, sleeping

    public static let restAfter: TimeInterval = 10 * 60
    public static let sleepAfter: TimeInterval = 30 * 60

    /// 앉은 지 10분이 지나거나 퇴근시간이 지나면 엎드리고, 30분이 지나면 몸을 말고 잔다. 알림이 떠 있는 동안에는 앉은 채로 기뻐한다.
    public static func automatic(for status: WorkStatus, celebrating: Bool, sittingFor: TimeInterval) -> Pose {
        if celebrating { return .sitting }
        if sittingFor >= sleepAfter { return .sleeping }
        return status == .done || sittingFor >= restAfter ? .lying : .sitting
    }
}

/// 종료 시각 기준이라 잠자기 후에도 정확하다.
public struct Countdown: Equatable {
    public let end: Date
    public init(seconds: TimeInterval, from now: Date) { end = now.addingTimeInterval(seconds) }
    public func remaining(at now: Date) -> TimeInterval { max(0, end.timeIntervalSince(now)) }
    public func isFinished(at now: Date) -> Bool { now >= end }
}

public enum Format {
    /// 24시간제 "HH:mm".
    public static func clock(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    /// 남은 시간 "시:분". 분은 올림.
    public static func hoursMinutes(_ t: TimeInterval) -> String {
        let m = Int((t / 60).rounded(.up))
        return String(format: "%d:%02d", m / 60, m % 60)
    }
    public static func minutesSeconds(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

public enum MonthGrid {
    /// 일요일부터 시작하는 이번 달 칸. 빈칸은 nil.
    public static func days(for date: Date, calendar: Calendar = .current) -> [Int?] {
        guard let first = calendar.dateInterval(of: .month, for: date)?.start,
              let count = calendar.range(of: .day, in: .month, for: date)?.count else { return [] }
        let blanks = calendar.component(.weekday, from: first) - 1
        return Array(repeating: nil, count: blanks) + (1...count).map { $0 }
    }
}
