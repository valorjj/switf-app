// 오리지널 기본 캐릭터 "모카"의 파츠 PNG를 만든다: swift run AssetGen Resources/Characters/moka <미리보기.png>
import AppKit

let args = CommandLine.arguments
guard args.count == 3 else { fatalError("usage: AssetGen <out-folder> <preview.png>") }
let out = URL(fileURLWithPath: args[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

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

func ear(_ c: CGContext) { // 왼쪽 귀. 오른쪽은 좌우 반전
    shape(c, path(150, 235, [[95, 150, 120, 62], [215, 85, 270, 175]]), fur)
    shape(c, path(166, 200, [[135, 150, 142, 105], [190, 120, 222, 168]]), coral, stroke: false)
}
func mirrored(_ c: CGContext, _ d: (CGContext) -> Void) {
    c.saveGState(); c.translateBy(x: CGFloat(size), y: 0); c.scaleBy(x: -1, y: 1); d(c); c.restoreGState()
}
func bothSides(_ c: CGContext, _ d: (CGContext) -> Void) { d(c); mirrored(c, d) }

let parts: [(String, CGImage)] = [
    ("tail", canvas { c in
        let tail = path(365, 520, [[450, 560, 560, 510, 555, 400], [552, 330, 500, 300, 470, 335], [500, 400, 440, 450, 360, 455]])
        shape(c, tail, fur, stroke: false)
        c.saveGState(); c.addPath(tail); c.clip()
        c.setStrokeColor(deep)
        stroke(c, path(425, 400, [[475, 460, 480, 570]], close: false), 26)
        stroke(c, path(470, 380, [[530, 420, 570, 500]], close: false), 26)
        shape(c, oval(515, 318, 70, 46), cream, stroke: false)
        c.restoreGState()
        c.setStrokeColor(line); stroke(c, tail, 9)
    }),
    ("ear-left", canvas(ear)),
    ("ear-right", canvas { mirrored($0, ear) }),
    ("body", canvas { c in
        bothSides(c) { shape($0, oval(255, 540, 34, 20), deep) }
        shape(c, path(225, 390, [[185, 545, 300, 545], [415, 545, 375, 390]]), fur)
        shape(c, oval(300, 475, 50, 52), cream, stroke: false)
    }),
    ("arm-left", canvas { shape($0, path(222, 418, [[170, 445, 182, 482], [205, 498, 238, 450]]), deep) }),
    ("arm-right", canvas { c in mirrored(c) { shape($0, path(222, 418, [[170, 445, 182, 482], [205, 498, 238, 450]]), deep) } }),
    ("sprout", canvas { c in
        stroke(c, path(300, 165, [[296, 130, 302, 105]], close: false), 9)
        shape(c, path(302, 108, [[250, 108, 240, 62], [298, 58, 302, 108]]), leaf)
        shape(c, path(302, 108, [[312, 62, 358, 66], [352, 112, 302, 108]]), leaf)
    }),
    ("head", canvas { c in
        let head = path(300, 152, [[420, 152, 485, 225, 480, 300], [474, 385, 380, 425, 300, 425], [220, 425, 126, 385, 120, 300], [115, 225, 180, 152, 300, 152]])
        shape(c, head, fur, stroke: false)
        c.saveGState(); c.addPath(head); c.clip()
        bothSides(c) { shape($0, oval(205, 385, 125, 92), cream, stroke: false) }
        c.restoreGState()
        stroke(c, head, 9)
        bothSides(c) { shape($0, oval(172, 345, 24, 14), coral, stroke: false) }
        shape(c, path(284, 318, [[300, 310, 316, 318], [312, 336, 300, 338], [288, 336, 284, 318]]), line, stroke: false)
    }),
    ("eyes-open", canvas { c in bothSides(c) {
        shape($0, oval(222, 288, 15, 21), line, stroke: false)
        shape($0, oval(227, 280, 5, 6), cream, stroke: false)
    } }),
    ("eyes-closed", canvas { c in bothSides(c) { stroke($0, path(202, 291, [[242, 291]], close: false)) } }),
    ("eyes-happy", canvas { c in bothSides(c) { stroke($0, path(198, 299, [[222, 262, 246, 299]], close: false), 9) } }),
    ("mouth", canvas { stroke($0, path(280, 352, [[300, 368, 320, 352]], close: false), 7) }),
    ("mouth-happy", canvas { c in
        let m = path(268, 348, [[332, 348], [328, 392, 300, 392], [272, 392, 268, 348]])
        shape(c, m, line, stroke: false)
        c.saveGState(); c.addPath(m); c.clip(); shape(c, oval(300, 388, 22, 15), coral, stroke: false); c.restoreGState()
        stroke(c, m, 7)
    }),
]
func write(_ i: CGImage, _ u: URL) throws { try NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: u) }
for (n, i) in parts { try write(i, out.appendingPathComponent("\(n).png")) }

func compose(_ hide: Set<String>) -> CGImage {
    canvas { c in
        c.translateBy(x: 0, y: CGFloat(size)); c.scaleBy(x: 1, y: -1)
        for (n, i) in parts where !hide.contains(n) { c.draw(i, in: CGRect(x: 0, y: 0, width: size, height: size)) }
    }
}
try write(compose(["eyes-closed", "eyes-happy", "mouth-happy"]), URL(fileURLWithPath: args[2]))
try write(compose(["eyes-open", "eyes-closed", "mouth"]), URL(fileURLWithPath: args[2].replacingOccurrences(of: ".png", with: "-happy.png")))
