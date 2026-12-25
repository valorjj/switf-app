// 엎드린 자세. 좌표는 바닥에 엎드린 사진(2000×1333) 기준이다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/Lying/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/bori-lying
import AppKit

N = 1840; X0 = 50; Y0 = -712; OUT = 1200
typealias Points = [(CGFloat, CGFloat)]
func filled(_ shapes: [Points], _ blur: CGFloat) -> Mask { mask(blur) { c in for s in shapes { c.addPath(spline(s)); c.fillPath() } } }

// 1. 배경 제거, 가장자리에 묻은 밝은 바닥색을 안쪽 털색으로 되돌린다
let base = cutout()
var cat = read(base)
let inside = depth(base, 7), inner = context(N)
do {
    let s = base.data!.assumingMemoryBound(to: UInt8.self), d = inner.data!.assumingMemoryBound(to: UInt8.self)
    for i in 0..<N * N where inside[i] > 0.93 { for q in 0..<4 { d[i * 4 + q] = s[i * 4 + q] } }
}
let near = read(blurred(inner, 9))
for i in 0..<N * N where cat.p[i * 4 + 3] > 0 {
    let k = 1 - step(0.7, 0.97, inside[i])
    if k > 0, near.p[i * 4 + 3] > 0.004 {
        for q in 0..<3 { let c = cat.p[i * 4 + q]; cat.p[i * 4 + q] += (min(c, near.p[i * 4 + q] * 1.12 + 0.01) - c) * k }
    }
}
cat = extendColors(cat, inside: inside, from: 0.93, reach: 9)
let edge = smoothAlpha(base, 4.5)
for i in 0..<N * N { cat.p[i * 4 + 3] = edge[i] }

// 2. 귀
let earL: Points = [(1352, 250), (1360, 205), (1366, 150), (1395, 106), (1430, 104), (1466, 133), (1492, 175), (1512, 214), (1503, 236), (1470, 246), (1430, 262), (1395, 280), (1362, 284)]
let earR: Points = [(1748, 142), (1700, 145), (1650, 163), (1606, 182), (1596, 205), (1612, 238), (1640, 256), (1668, 268), (1692, 246), (1722, 205), (1752, 165)]
save(times(cat, area(earL, 5)), "ear-left"); save(times(cat, area(earR, 5)), "ear-right")
let gone = filled([[(1335, 90), (1435, 88), (1470, 138), (1473, 183), (1460, 210), (1425, 230), (1385, 240), (1335, 238)],
                   [(1765, 125), (1690, 132), (1642, 160), (1631, 190), (1642, 216), (1664, 230), (1705, 246), (1765, 200)]], 4)

// 3. 머리
let jaw: Points = [(1346, 380), (1366, 412), (1400, 432), (1440, 446), (1490, 464), (1525, 484), (1558, 492), (1595, 480), (1625, 456), (1648, 428), (1690, 385)]
let headMask = mask(5) { c in
    let p = CGMutablePath(); p.move(to: CGPoint(x: 1320, y: 40)); p.addLine(to: CGPoint(x: 1328, y: 270)); p.addLine(to: CGPoint(x: 1334, y: 350))
    for j in jaw { p.addLine(to: CGPoint(x: j.0, y: j.1)) }
    p.addLine(to: CGPoint(x: 1780, y: 40)); p.closeSubpath(); c.addPath(p); c.fillPath()
}
save(times(times(cat, headMask), gone, invert: true), "head")

// 4. 몸통: 머리 뒤는 가슴 털로 채우고, 꼬리는 뿌리만 남긴다
let hidden = mask(5) { c in
    let p = CGMutablePath()
    p.addPath(spline([(1356, 362), (1385, 350), (1440, 366), (1520, 404), (1590, 414), (1650, 405), (1678, 412)], closed: false))
    p.addLine(to: CGPoint(x: 1800, y: 400)); p.addLine(to: CGPoint(x: 1800, y: 0)); p.addLine(to: CGPoint(x: 1352, y: 0)); p.closeSubpath(); c.addPath(p); c.fillPath()
}
let tailGone = filled([[(40, 330), (200, 340), (290, 400), (352, 410), (352, 500), (345, 590), (260, 600), (120, 520), (40, 440)]], 6)
let filledIn = mirrored(cat, along: [(1358, 400)] + jaw.dropFirst().map { ($0.0, $0.1 - 2) }, up: true, depth: 110, jump: 3)
save(times(times(filledIn, hidden, invert: true), tailGone, invert: true), "body")

// 5. 꼬리 두 마디
save(times(cat, area([(420, 418), (330, 420), (284, 436), (244, 470), (204, 514), (222, 552), (300, 590), (372, 588), (398, 530), (424, 470)], 7)), "tail-root")
save(times(cat, area([(60, 400), (90, 350), (200, 355), (262, 405), (282, 448), (262, 500), (222, 538), (180, 530), (120, 460)], 6)), "tail-tip")

// 6. 감은 눈
let eyeShapes: [Points] = [[(1479, 336), (1492, 328), (1514, 331), (1527, 345), (1519, 361), (1501, 365), (1485, 353)], [(1609, 358), (1619, 344), (1638, 337), (1652, 338), (1649, 353), (1636, 363), (1618, 367)]]
var lid = Layer(p: [Float](repeating: 0, count: N * N * 4))
let lidMask = mask(3) { c in for e in eyeShapes { c.addPath(spline(e)); c.setLineWidth(8); c.drawPath(using: .fillStroke) } }
for y in 0..<N - 40 { for x in 0..<N {
    let i = y * N + x; guard lidMask[i] > 0 else { continue }
    let f = ((y + 38) * N + x) * 4
    for q in 0..<3 { lid.p[i * 4 + q] = cat.p[f + q] }
    lid.p[i * 4 + 3] = lidMask[i]
} }
let closed: [Points] = [[(1477, 339), (1487, 352), (1501, 358), (1517, 357), (1531, 351)], [(1606, 362), (1618, 363), (1634, 357), (1648, 345), (1654, 338)]]
func line(_ dy: CGFloat, _ w: CGFloat, _ blur: CGFloat) -> Mask { mask(blur) { c in for l in closed { c.addPath(spline(l.map { ($0.0, $0.1 + dy) }, closed: false)); c.setLineWidth(w); c.strokePath() } } }
let bulge = line(-9, 9, 4.5), dark = line(0, 3.6, 0.9), glint = line(4.2, 1.8, 1.1), tone: [Float] = [0.40, 0.31, 0.27]
for i in 0..<N * N where lid.p[i * 4 + 3] > 0 || dark[i] > 0 {
    for q in 0..<3 {
        var v = lid.p[i * 4 + q]
        v += (tone[q] - v) * bulge[i] * 0.45; v += (0.03 - v) * dark[i]; v += (tone[q] * 1.2 - v) * glint[i] * 0.4
        lid.p[i * 4 + q] = v
    }
    lid.p[i * 4 + 3] = max(lid.p[i * 4 + 3], dark[i])
}
save(lid, "eyes-closed")
