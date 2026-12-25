import Foundation

/// 제자리에서 걸어 나갔다가 돌아오는 산책. 거리는 배율 1일 때의 포인트다.
public struct Stroll: Equatable {
    /// 발이 미끄러져 보이지 않도록 걸음 폭에 맞춘 속도(초당 포인트)
    public static let speed = 48.0
    /// 앉아 있는 동안 이 간격으로 산책한다.
    public static let interval: TimeInterval = 4 * 60
    public var start: Date
    public let direction: Double
    public let distance: Double

    /// 여유가 넓은 쪽으로 간다. 좁으면 가지 않는다.
    public init?(start: Date, left: Double, right: Double) {
        let room = max(left, right)
        guard room >= 80 else { return nil }
        self.start = start
        direction = right > left ? 1 : -1
        distance = min(480, room)
    }

    /// 끝에서 멈춰 돌아서는 시간
    public static let turning = 1.1

    private var outbound: Double { distance / Self.speed }
    /// 실제로 걸은 시간. 서 있는 동안에는 늘지 않아 발도 멈춘다.
    public func walkTime(at now: Date) -> Double {
        let t = max(0, now.timeIntervalSince(start))
        return min(2 * outbound, t < outbound ? t : max(outbound, t - Self.turning))
    }
    public func offset(at now: Date) -> Double {
        let w = walkTime(at: now) * Self.speed
        return direction * (w < distance ? w : max(0, 2 * distance - w))
    }
    /// 바라보는 쪽. 오른쪽이 1, 왼쪽이 -1이고 돌아서는 동안에는 그 사이를 지난다.
    public func facing(at now: Date) -> Double {
        let p = (now.timeIntervalSince(start) - outbound) / Self.turning
        return direction * cos(.pi * min(1, max(0, (p - 0.3) / 0.4)))
    }
    public func isFinished(at now: Date) -> Bool { now.timeIntervalSince(start) >= 2 * outbound + Self.turning }
}
