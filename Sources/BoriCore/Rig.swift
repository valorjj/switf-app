import Foundation

public enum Expression: String, Codable { case normal, blink, happy }

/// 기준점을 중심으로 좌우로 흔들리는 움직임.
public struct Motion: Codable, Equatable {
    public var degrees: Double
    public var period: Double
    /// 움직임 사이에 쉬는 시간(초). 0이면 계속 흔들린다.
    public var rest: Double?
    public var phase: Double?
    /// 걸음. hip은 다리 전체를 앞뒤로, knee는 발을 들 때만 무릎 아래를 굽힌다.
    public var gait: Gait?
    public enum Gait: String, Codable { case hip, knee, sway }
    /// 사진 속 다리가 이미 기울어 있는 만큼 더하는 각도(hip에만 쓴다)
    public var bias: Double?
    /// 한 걸음에서 발이 땅을 딛고 있는 비율
    public static let stance = 0.65

    public init(degrees: Double, period: Double, rest: Double? = nil, phase: Double? = nil, gait: Gait? = nil) {
        self.gait = gait
        self.degrees = degrees; self.period = period; self.rest = rest; self.phase = phase
    }

    public func angle(at t: Double) -> Double {
        let rest = max(0, rest ?? 0)
        guard period > 0 else { return 0 }
        let u = (t + (phase ?? 0)).truncatingRemainder(dividingBy: period + rest)
        guard u >= 0, u < period else { return 0 }
        let x = u / period
        let lift = (x - Self.stance) / (1 - Self.stance) // 발을 옮기는 구간에서 0→1
        switch gait {
        case .hip: return (bias ?? 0) + (lift < 0 ? degrees * (2 * x / Self.stance - 1) : degrees * cos(lift * .pi))
        case .knee: return degrees * sin(max(0, lift) * .pi)
        case .sway: return degrees * sin(4 * .pi * x) // 걸음마다 몸통이 살짝 흔들린다
        case nil: break
        }
        if rest == 0 { return degrees * sin(2 * .pi * x) }
        return degrees * sin(4 * .pi * x) * sin(.pi * x) // 두 번 쫑긋
    }
}

public struct Part: Codable, Equatable {
    public var image: String
    /// 회전 중심. 캔버스 왼쪽 위 (0,0), 오른쪽 아래 (1,1).
    public var anchor: [Double]?
    public var motion: Motion?
    /// 이 파츠가 보이는 표정. 생략하면 항상 보인다.
    public var show: [Expression]?
    /// 함께 움직이는 관절 이름. 예: 귀, 눈, 입이 모두 "head"를 따라간다.
    public var joint: String?

    public init(image: String, anchor: [Double]? = nil, motion: Motion? = nil, show: [Expression]? = nil, joint: String? = nil) {
        self.image = image; self.anchor = anchor; self.motion = motion; self.show = show; self.joint = joint
    }
    public func isVisible(in e: Expression) -> Bool { show?.contains(e) ?? true }
}

/// 여러 파츠를 한꺼번에 돌리는 관절.
public struct Joint: Codable, Equatable {
    public var anchor: [Double]
    public var motion: Motion
    public init(anchor: [Double], motion: Motion) { self.anchor = anchor; self.motion = motion }
}

public enum RigError: LocalizedError, Equatable {
    case missingRig, unreadable, empty, badPart(String), badJoint(String)
    public var errorDescription: String? {
        switch self {
        case .missingRig: "폴더 안에 rig.json이 없습니다."
        case .unreadable: "rig.json 형식이 올바르지 않습니다."
        case .empty: "rig.json에 파츠가 없습니다."
        case .badPart(let n): "파츠를 읽을 수 없습니다: \(n)"
        case .badJoint(let n): "관절 설정이 올바르지 않습니다: \(n)"
        }
    }
}

/// 뒤에서 앞 순서로 쌓는 파츠 목록. 모든 PNG는 같은 캔버스 크기다.
public struct Rig: Codable, Equatable {
    public var name: String
    public var parts: [Part]
    public var joints: [String: Joint]?
    /// 기본 크기에 곱하는 배율. 옆으로 긴 자세를 크게 보일 때 쓴다.
    public var scale: Double?
    /// 캔버스 위쪽의 빈 비율(0~1). 말풍선이 캐릭터 가까이 붙게 한다.
    public var top: Double?
    /// 숨쉬기와 몸 갸웃거림의 세기(기본 1). 자는 자세는 크게 숨 쉬고 기울지 않는다.
    public var breath: Double?
    public var tilt: Double?
    /// 말풍선을 붙일 쪽. 머리가 한쪽에 치우친 자세에 쓰고, 없으면 가운데다.
    public var bubble: Side?
    public enum Side: String, Codable { case left, right }
    public init(name: String, parts: [Part], joints: [String: Joint]? = nil) {
        self.name = name; self.parts = parts; self.joints = joints
    }

    public static func load(from folder: URL) throws -> Rig {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("rig.json"))
        else { throw RigError.missingRig }
        guard let rig = try? JSONDecoder().decode(Rig.self, from: data) else { throw RigError.unreadable }
        guard !rig.parts.isEmpty else { throw RigError.empty }
        for p in rig.parts {
            let plain = p.image == (p.image as NSString).lastPathComponent && !p.image.hasPrefix(".")
            guard plain, p.anchor.map({ $0.count == 2 }) ?? true,
                  FileManager.default.fileExists(atPath: folder.appendingPathComponent(p.image).path)
            else { throw RigError.badPart(p.image) }
        }
        for (n, j) in rig.joints ?? [:] where j.anchor.count != 2 { throw RigError.badJoint(n) }
        for n in rig.parts.compactMap(\.joint) where rig.joints?[n] == nil { throw RigError.badJoint(n) }
        return rig
    }

    /// 캐릭터가 차지하는 크기. 잘못된 값은 쓸 수 있는 범위로 맞춘다.
    public func size(base: Double) -> (width: Double, height: Double) {
        let side = base * min(2, max(0.5, scale ?? 1))
        return (side, side * (1 - min(0.9, max(0, top ?? 0))))
    }

    public func expression(at t: Double, happy: Bool) -> Expression {
        func has(_ e: Expression) -> Bool { parts.contains { $0.show?.contains(e) == true } }
        if happy, has(.happy) { return .happy }
        if has(.blink), t.truncatingRemainder(dividingBy: 4.3) < 0.14 { return .blink }
        return .normal
    }
}
