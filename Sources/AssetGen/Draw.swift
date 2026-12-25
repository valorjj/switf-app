import AppKit

let size = 600
func rgb(_ h: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
}
let line = rgb(0x5B4778), fur = rgb(0xBFA8E6), deep = rgb(0x8F74C4), cream = rgb(0xFFF4E3)
let coral = rgb(0xFF9E8A), leaf = rgb(0x7CC78F)

func canvas(_ draw: (CGContext) -> Void) -> CGImage {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: CGFloat(size)); c.scaleBy(x: 1, y: -1)
    c.setLineCap(.round); c.setLineJoin(.round); c.setStrokeColor(line); c.setLineWidth(9)
    draw(c)
    return c.makeImage()!
}
func path(_ x: CGFloat, _ y: CGFloat, _ curves: [[CGFloat]], close: Bool = true) -> CGPath {
    let p = CGMutablePath(); p.move(to: CGPoint(x: x, y: y))
    for c in curves {
        if c.count == 2 { p.addLine(to: CGPoint(x: c[0], y: c[1])) }
        else if c.count == 4 { p.addQuadCurve(to: CGPoint(x: c[2], y: c[3]), control: CGPoint(x: c[0], y: c[1])) }
        else { p.addCurve(to: CGPoint(x: c[4], y: c[5]), control1: CGPoint(x: c[0], y: c[1]), control2: CGPoint(x: c[2], y: c[3])) }
    }
    if close { p.closeSubpath() }
    return p
}
func shape(_ c: CGContext, _ p: CGPath, _ fill: CGColor, stroke: Bool = true) {
    c.addPath(p); c.setFillColor(fill); c.fillPath()
    if stroke { c.addPath(p); c.strokePath() }
}
func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
}
func stroke(_ c: CGContext, _ p: CGPath, _ w: CGFloat = 8) { c.setLineWidth(w); c.addPath(p); c.strokePath() }

func gradient(_ c: CGContext, _ p: CGPath, _ colors: [CGColor], _ stops: [CGFloat], from: CGPoint, to: CGPoint) {
    c.saveGState(); c.addPath(p); c.clip()
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: stops)!
    c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    c.restoreGState()
}
func radial(_ c: CGContext, _ p: CGPath, _ colors: [CGColor], _ stops: [CGFloat], center: CGPoint, radius: CGFloat) {
    c.saveGState(); c.addPath(p); c.clip()
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: stops)!
    c.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: .drawsAfterEndLocation)
    c.restoreGState()
}
/// 가장자리가 부드럽게 번지는 도형. 도형은 화면 밖에 그리고 그림자만 남긴다.
/// 그림자의 거리와 번짐은 배율·반전을 따르지 않으므로 직접 곱한다.
func soft(_ c: CGContext, _ p: CGPath, _ color: CGColor, blur: CGFloat) {
    let k = c.ctm.a
    c.saveGState()
    c.setShadow(offset: CGSize(width: 3000 * k, height: 0), blur: blur * abs(k), color: color)
    var t = CGAffineTransform(translationX: -3000, y: 0)
    c.addPath(p.copy(using: &t)!); c.setFillColor(CGColor(gray: 0, alpha: 1)); c.fillPath()
    c.restoreGState()
}
