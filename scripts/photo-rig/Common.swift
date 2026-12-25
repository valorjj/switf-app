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
