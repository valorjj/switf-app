// 사진 한 장을 파츠로 나눌 때 함께 쓰는 도구
import AppKit
import CoreImage
import Vision

let args = CommandLine.arguments
/// 정사각 작업 영역의 크기, 사진 안에서의 위치, 내보낼 크기. 자세마다 맨 처음에 정한다.
var N = 0, X0 = 0, Y0 = 0, OUT = 0
typealias Mask = [Float]
struct Layer { var p: [Float] } // RGBA, 알파를 곱하지 않은 값

func context(_ n: Int) -> CGContext {
    CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
/// 사진 좌표(왼쪽 위 원점)로 그리는 컨텍스트
func photoContext() -> CGContext {
    let c = context(N)
    c.translateBy(x: CGFloat(-X0), y: CGFloat(N + Y0)); c.scaleBy(x: 1, y: -1)
    c.setLineCap(.round); c.setLineJoin(.round)
    return c
}
func read(_ c: CGContext) -> Layer {
    let b = c.data!.assumingMemoryBound(to: UInt8.self); var o = [Float](repeating: 0, count: N * N * 4)
    for i in 0..<N * N {
        let a = Float(b[i * 4 + 3]) / 255; o[i * 4 + 3] = a
        if a > 0 { for q in 0..<3 { o[i * 4 + q] = min(1, Float(b[i * 4 + q]) / 255 / a) } }
    }
    return Layer(p: o)
}
func spline(_ a: [(CGFloat, CGFloat)], closed: Bool = true) -> CGPath {
    let p = a.map { CGPoint(x: $0.0, y: $0.1) }, n = p.count, path = CGMutablePath()
    func at(_ i: Int) -> CGPoint { closed ? p[(i + n) % n] : p[min(max(i, 0), n - 1)] }
    path.move(to: p[0])
    for i in 0..<(closed ? n : n - 1) {
        let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
        path.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6), control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
    }
    return path
}
let ci = CIContext()
func mask(_ blur: CGFloat, _ draw: (CGContext) -> Void) -> Mask {
    let c = photoContext(); c.setFillColor(.white); c.setStrokeColor(.white); draw(c)
    var im = c.makeImage()!
    if blur > 0 {
        let i = CIImage(cgImage: im)
        im = ci.createCGImage(i.clampedToExtent().applyingGaussianBlur(sigma: Double(blur)).cropped(to: i.extent), from: i.extent)!
    }
    let o = context(N); o.draw(im, in: CGRect(x: 0, y: 0, width: N, height: N))
    let b = o.data!.assumingMemoryBound(to: UInt8.self)
    return (0..<N * N).map { Float(b[$0 * 4 + 3]) / 255 }
}
func area(_ pts: [(CGFloat, CGFloat)], _ blur: CGFloat) -> Mask { mask(blur) { $0.addPath(spline(pts)); $0.fillPath() } }
func save(_ l: Layer, _ name: String) {
    let c = context(N), b = c.data!.assumingMemoryBound(to: UInt8.self)
    for i in 0..<N * N { let a = min(1, max(0, l.p[i * 4 + 3])); b[i * 4 + 3] = UInt8(a * 255); for q in 0..<3 { b[i * 4 + q] = UInt8(min(1, max(0, l.p[i * 4 + q])) * a * 255) } }
    let o = context(OUT); o.interpolationQuality = .high; o.draw(c.makeImage()!, in: CGRect(x: 0, y: 0, width: OUT, height: OUT))
    try! NSBitmapImageRep(cgImage: o.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2] + "/" + name + ".png"))
}
func step(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

/// 사진에서 고양이만 오려 작업 영역에 놓는다
func cutout() -> CGContext {
    let photo = NSImage(contentsOfFile: args[1])!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
    let request = VNGenerateForegroundInstanceMaskRequest(), handler = VNImageRequestHandler(cgImage: photo)
    try! handler.perform([request])
    let found = request.results!.first!
    let image = CIImage(cvPixelBuffer: try! found.generateMaskedImage(ofInstances: found.allInstances, from: handler, croppedToInstancesExtent: false))
    let c = context(N)
    c.draw(ci.createCGImage(image, from: image.extent)!, in: CGRect(x: -X0, y: N + Y0 - photo.height, width: photo.width, height: photo.height))
    return c
}
func blurred(_ c: CGContext, _ sigma: Double) -> CGContext {
    let i = CIImage(cgImage: c.makeImage()!), o = context(N)
    o.draw(ci.createCGImage(i.applyingGaussianBlur(sigma: sigma).cropped(to: i.extent), from: i.extent)!, in: CGRect(x: 0, y: 0, width: N, height: N))
    return o
}
/// 가장자리에서 안쪽으로 갈수록 1에 가까워지는 값
func depth(_ c: CGContext, _ sigma: Double) -> Mask {
    let o = blurred(c, sigma), b = o.data!.assumingMemoryBound(to: UInt8.self)
    return (0..<N * N).map { Float(b[$0 * 4 + 3]) / 255 }
}
func times(_ l: Layer, _ m: Mask, invert: Bool = false) -> Layer {
    var o = l; for i in 0..<N * N { o.p[i * 4 + 3] *= invert ? 1 - m[i] : m[i] }; return o
}
/// 세로줄마다 경계선을 기준으로 거울처럼 접어 가려진 털을 채운다
func mirrored(_ l: Layer, along edge: [(CGFloat, CGFloat)], up: Bool, depth: Int, jump: Int) -> Layer {
    var o = l
    for x in Int(edge.first!.0)...Int(edge.last!.0) {
        guard let k = edge.indices.dropLast().first(where: { edge[$0 + 1].0 >= CGFloat(x) }) else { continue }
        let a = edge[k], b = edge[k + 1], y = Int(a.1 + (b.1 - a.1) * (CGFloat(x) - a.0) / (b.0 - a.0)), px = x - X0
        for d in -jump..<depth {
            let to = (up ? y - d : y + d) - Y0, from = (up ? y + d + 2 * jump : y - d - 2 * jump) - Y0
            guard to >= 0, to < N, from >= 0, from < N else { continue }
            for q in 0..<4 { o.p[(to * N + px) * 4 + q] = l.p[(from * N + px) * 4 + q] }
        }
    }
    return o
}

/// 가장자리 안쪽 색을 바깥으로 넓혀, 배경이 비친 테두리를 없애고 윤곽을 다시 그릴 여유를 만든다.
/// 색은 `reach` 바깥까지 채워지고 알파는 바꾸지 않는다.
func extendColors(_ l: Layer, inside: Mask, from solid: Float, reach: Double, brighter: Float = 1.06) -> Layer {
    var o = l
    let c = context(N), b = c.data!.assumingMemoryBound(to: UInt8.self)
    for i in 0..<N * N where inside[i] > solid {
        for q in 0..<3 { b[i * 4 + q] = UInt8(min(1, max(0, l.p[i * 4 + q])) * 255) }
        b[i * 4 + 3] = 255
    }
    let near = read(blurred(c, reach)), far = read(blurred(c, reach * 2.6))
    for i in 0..<N * N where inside[i] <= solid {
        let n = near.p[i * 4 + 3] > 0.03 ? near : far
        guard n.p[i * 4 + 3] > 0.004 else { continue }
        let k = 1 - step(solid - 0.3, solid, inside[i]), here = l.p[i * 4 + 3] > 0.9
        for q in 0..<3 {
            let e = n.p[i * 4 + q], c = here ? min(l.p[i * 4 + q], e * brighter) : e
            o.p[i * 4 + q] += (c - o.p[i * 4 + q]) * (here ? k : 1)
        }
    }
    return o
}
/// 자동으로 딴 윤곽의 잔 굴곡을 없앤다
func smoothAlpha(_ c: CGContext, _ sigma: Double) -> Mask { depth(c, sigma).map { step(0.5, 0.78, $0) } }

/// 윤곽을 따라 바깥으로 살짝 누운 짧은 털. side는 진행 방향의 어느 쪽이 바깥인지(+1 왼쪽, -1 오른쪽)
func fringe(_ c: CGContext, _ edge: [(CGFloat, CGFloat)], side: CGFloat, length: CGFloat, seed: UInt64) {
    var r = seed
    func random(_ a: CGFloat, _ b: CGFloat) -> CGFloat { r ^= r << 13; r ^= r >> 7; r ^= r << 17; return a + (b - a) * CGFloat(r % 10007) / 10007 }
    for i in 0..<edge.count - 1 {
        let a = edge[max(0, i - 1)], b = edge[i], d = edge[i + 1], e = edge[min(edge.count - 1, i + 2)]
        for _ in 0..<Int(hypot(d.0 - b.0, d.1 - b.1) / 1.5) {
            let t = random(0, 1), t2 = t * t, t3 = t2 * t
            func at(_ p: CGFloat, _ q: CGFloat, _ s: CGFloat, _ u: CGFloat) -> CGFloat { 0.5 * (2 * q + (s - p) * t + (2 * p - 5 * q + 4 * s - u) * t2 + (3 * q - p - 3 * s + u) * t3) }
            func slope(_ p: CGFloat, _ q: CGFloat, _ s: CGFloat, _ u: CGFloat) -> CGFloat { 0.5 * ((s - p) + 2 * (2 * p - 5 * q + 4 * s - u) * t + 3 * (3 * q - p - 3 * s + u) * t2) }
            let x = at(a.0, b.0, d.0, e.0), y = at(a.1, b.1, d.1, e.1), dir = atan2(slope(a.1, b.1, d.1, e.1), slope(a.0, b.0, d.0, e.0)) + side * random(0.12, 0.5), n = length * random(0.4, 1)
            c.setLineWidth(random(1.4, 2.6)); c.setAlpha(random(0.2, 0.65))
            c.move(to: CGPoint(x: x - cos(dir) * 7, y: y - sin(dir) * 7)); c.addLine(to: CGPoint(x: x + cos(dir) * n, y: y + sin(dir) * n)); c.strokePath()
        }
    }
    c.setAlpha(1)
}

typealias Points = [(CGFloat, CGFloat)]
func polygon(_ p: Points, _ blur: CGFloat) -> Mask {
    mask(blur) { c in c.move(to: CGPoint(x: p[0].0, y: p[0].1)); for q in p.dropFirst() { c.addLine(to: CGPoint(x: q.0, y: q.1)) }; c.closePath(); c.fillPath() }
}
/// 흔들리는 귀처럼 바깥 윤곽이 움직이는 곳에서, 뒤에 남길 그림의 가장자리만 깎는다
func rim(_ region: Mask, _ inside: Mask) -> Mask { (0..<N * N).map { region[$0] * (1 - step(0.78, 0.97, inside[$0])) } }
/// 감은 눈: 근처 털을 옮겨 눈을 덮고 선을 긋는다. from은 털을 가져올 곳까지의 거리
func closedEye(_ l: inout Layer, _ cat: Layer, eye: Points, from: (Int, Int), line: Points, width: CGFloat) {
    let cover = mask(width * 0.9) { c in c.addPath(spline(eye)); c.setLineWidth(width * 3); c.drawPath(using: .fillStroke) }
    let ink = mask(width * 0.3) { c in c.addPath(spline(line, closed: false)); c.setLineWidth(width); c.strokePath() }
    let soft = mask(width) { c in c.addPath(spline(line.map { ($0.0, $0.1 - width) }, closed: false)); c.setLineWidth(width * 1.6); c.strokePath() }
    for i in 0..<N * N where cover[i] > 0 || ink[i] > 0 {
        let f = (i + from.1 * N + from.0) * 4
        for q in 0..<3 {
            var v = cat.p[f + q]
            v += (v * 0.72 - v) * soft[i]; v += ([0.16, 0.11, 0.09][q] - v) * ink[i] * 0.92
            l.p[i * 4 + q] = v
        }
        l.p[i * 4 + 3] = max(cover[i], ink[i])
    }
}
