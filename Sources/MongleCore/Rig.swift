import Foundation

public enum Expression: String, Codable { case normal, blink, happy }

/// 기준점을 중심으로 좌우로 흔들리는 움직임.
public struct Motion: Codable, Equatable {
    public var degrees: Double
    public var period: Double
    /// 움직임 사이에 쉬는 시간(초). 0이면 계속 흔들린다.
    public var rest: Double?
    public var phase: Double?

    public init(degrees: Double, period: Double, rest: Double? = nil, phase: Double? = nil) {
        self.degrees = degrees; self.period = period; self.rest = rest; self.phase = phase
    }

    public func angle(at t: Double) -> Double {
        let rest = max(0, rest ?? 0)
        guard period > 0 else { return 0 }
        let u = (t + (phase ?? 0)).truncatingRemainder(dividingBy: period + rest)
        guard u >= 0, u < period else { return 0 }
        let x = u / period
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

    public init(image: String, anchor: [Double]? = nil, motion: Motion? = nil, show: [Expression]? = nil) {
        self.image = image; self.anchor = anchor; self.motion = motion; self.show = show
    }
    public func isVisible(in e: Expression) -> Bool { show?.contains(e) ?? true }
}

public enum RigError: LocalizedError, Equatable {
    case missingRig, unreadable, empty, badPart(String)
    public var errorDescription: String? {
        switch self {
        case .missingRig: "폴더 안에 rig.json이 없습니다."
        case .unreadable: "rig.json 형식이 올바르지 않습니다."
        case .empty: "rig.json에 파츠가 없습니다."
        case .badPart(let n): "파츠를 읽을 수 없습니다: \(n)"
        }
    }
}

/// 뒤에서 앞 순서로 쌓는 파츠 목록. 모든 PNG는 같은 캔버스 크기다.
public struct Rig: Codable, Equatable {
    public var name: String
    public var parts: [Part]
    public init(name: String, parts: [Part]) { self.name = name; self.parts = parts }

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
        return rig
    }

    public func expression(at t: Double, happy: Bool) -> Expression {
        func has(_ e: Expression) -> Bool { parts.contains { $0.show?.contains(e) == true } }
        if happy, has(.happy) { return .happy }
        if has(.blink), t.truncatingRemainder(dividingBy: 4.3) < 0.14 { return .blink }
        return .normal
    }
}
