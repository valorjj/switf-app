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
