import AppKit

/// 800×800 좌표에 2배로 그린 뒤 줄여서 내보내는 털 그림 도구.
enum Fur {
    static let units = 800, scale = 2

    struct Random { // 실행할 때마다 같은 그림이 나오도록 고정된 난수
        var s: UInt64
        mutating func next() -> CGFloat {
            s ^= s << 13; s ^= s >> 7; s ^= s << 17
            return CGFloat(s % 1_000_003) / 1_000_003
        }
        mutating func range(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * next() }
    }

    static func context() -> CGContext {
        let n = units * scale
        let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: CGFloat(n)); c.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
        c.setLineCap(.round); c.setLineJoin(.round)
        return c
    }

    static func image(_ draw: (CGContext) -> Void) -> CGImage {
        let c = context(); draw(c)
        let o = CGContext(data: nil, width: units, height: units, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        o.interpolationQuality = .high
        o.draw(c.makeImage()!, in: CGRect(x: 0, y: 0, width: units, height: units))
        return o.makeImage()!
    }

    /// 점들을 부드럽게 잇는 곡선(Catmull-Rom).
    static func spline(_ p: [CGPoint], closed: Bool = true) -> CGPath {
        let path = CGMutablePath(), n = p.count
        func at(_ i: Int) -> CGPoint { closed ? p[(i + n) % n] : p[min(max(i, 0), n - 1)] }
        path.move(to: p[0])
        for i in 0..<(closed ? n : n - 1) {
            let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
            path.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                          control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
        }
        if closed { path.closeSubpath() }
        return path
    }

    /// 밑색을 칠하고, 그 색을 읽어 결 방향으로 털을 한 올씩 얹는다.
    static func layer(_ c: CGContext, _ shape: CGPath, seed: UInt64, density: CGFloat, length: CGFloat, width: CGFloat = 1.1,
                      contrast: CGFloat = 0.16, base: (CGContext) -> Void, flow: (CGPoint) -> CGFloat) {
        let b = context()
        b.addPath(shape); b.clip(); base(b)
        c.saveGState()
        c.concatenate(c.ctm.inverted())
        c.draw(b.makeImage()!, in: CGRect(x: 0, y: 0, width: units * scale, height: units * scale))
        c.restoreGState()

        let px = b.data!.assumingMemoryBound(to: UInt8.self), n = units * scale
        let box = shape.boundingBox
        var r = Random(s: seed)
        for _ in 0..<Int(box.width * box.height * density) {
            let p = CGPoint(x: r.range(box.minX, box.maxX), y: r.range(box.minY, box.maxY))
            let x = Int(p.x) * scale, y = Int(p.y) * scale
            guard x >= 0, y >= 0, x < n, y < n else { continue }
            let i = (y * n + x) * 4, a = CGFloat(px[i + 3]) / 255
            guard a > 0.15 else { continue }
            let k = 1 + r.range(-contrast, contrast), lift = r.next() > 0.86 ? r.range(0.02, 0.07) : 0
            func ch(_ o: Int) -> CGFloat { min(1, CGFloat(px[i + o]) / 255 / a * k + lift) }
            let ang = flow(p) + r.range(-0.22, 0.22), len = length * r.range(0.55, 1.25), bend = r.range(-0.18, 0.18)
            let m = CGPoint(x: p.x + cos(ang + bend) * len * 0.5, y: p.y + sin(ang + bend) * len * 0.5)
            let e = CGPoint(x: p.x + cos(ang) * len, y: p.y + sin(ang) * len)
            c.setStrokeColor(CGColor(srgbRed: ch(0), green: ch(1), blue: ch(2), alpha: a * r.range(0.35, 0.8)))
            c.setLineWidth(width * r.range(0.6, 1.2))
            c.move(to: p); c.addQuadCurve(to: e, control: m); c.strokePath()
        }
    }

    /// 몇 군데의 결 방향을 정해 주면 그 사이를 이어 준다.
    static func flow(_ guides: [(CGFloat, CGFloat, CGFloat)]) -> (CGPoint) -> CGFloat {
        { p in
            var x: CGFloat = 0, y: CGFloat = 0
            for (gx, gy, deg) in guides {
                let w = 1 / (pow(p.x - gx, 2) + pow(p.y - gy, 2) + 60)
                x += cos(deg * .pi / 180) * w; y += sin(deg * .pi / 180) * w
            }
            return atan2(y, x)
        }
    }
}
