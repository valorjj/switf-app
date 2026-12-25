// 앉은 자세. 좌표는 정면 사진(1333×2000) 기준이다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/Sitting/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/shami-photo
import AppKit

N = 1760; X0 = -202; Y0 = 55; OUT = 900

// 1. 배경 제거
let base = cutout()
var cat = read(base)

// 2. 역광 보정과 가장자리 정리
let eyeShapes: [[(CGFloat, CGFloat)]] = [[(696, 358), (714, 348), (736, 348), (758, 360), (769, 377), (752, 394), (730, 400), (708, 386)],
                                        [(974, 354), (958, 345), (936, 347), (916, 360), (905, 376), (922, 389), (944, 391), (966, 378)]]
let eyes = mask(3) { c in for e in eyeShapes { c.addPath(spline(e)); c.fillPath() } }
for i in 0..<N * N {
    let l = cat.p[i * 4] * 0.3 + cat.p[i * 4 + 1] * 0.6 + cat.p[i * 4 + 2] * 0.1
    let gain = l > 0 ? pow(l, 0.84) / l : 1, e = 1 + 0.45 * eyes[i]
    cat.p[i * 4] *= gain * 1.03 * e; cat.p[i * 4 + 1] *= gain * e; cat.p[i * 4 + 2] *= gain * 0.965 * (e + 0.06 * eyes[i])
    cat.p[i * 4 + 3] = step(0.3, 0.92, cat.p[i * 4 + 3])
}
// 가장자리에 묻은 배경색(연두, 흰 빛)을 털색으로 되돌린다
let inside = depth(base, 11)
for i in 0..<N * N where cat.p[i * 4 + 3] > 0 {
    let k = 1 - step(0.72, 0.99, inside[i]); guard k > 0 else { continue }
    let r = cat.p[i * 4], g = cat.p[i * 4 + 1], b = cat.p[i * 4 + 2]
    cat.p[i * 4 + 1] += (max(min(g, r * 0.935), r * 0.86) - g) * k
    cat.p[i * 4 + 2] += (max(min(b, r * 0.86), r * 0.78) - b) * k
    if i / N + Y0 > 1640 { for q in 0..<3 { cat.p[i * 4 + q] += (min(cat.p[i * 4 + q], [0.24, 0.215, 0.205][q]) - cat.p[i * 4 + q]) * k * k } } // 바닥 쪽은 어두운 꼬리색
}
// 3. 귀
let earL: [(CGFloat, CGFloat)] = [(560, 60), (640, 55), (700, 110), (768, 186), (742, 222), (700, 250), (660, 285), (622, 312), (585, 300), (570, 180)]
let earR: [(CGFloat, CGFloat)] = [(1115, 60), (1040, 55), (975, 110), (904, 186), (930, 220), (965, 245), (1005, 275), (1042, 308), (1085, 296), (1105, 180)]
save(times(cat, area(earL, 9)), "ear-left"); save(times(cat, area(earR, 9)), "ear-right")
// 머리에서는 귀 밑동만 남기고 지운다
let gone = mask(6) { c in
    for e in [[(530, 40), (640, 30), (700, 80), (742, 160), (708, 200), (662, 232), (622, 258), (560, 262), (530, 160)],
              [(1140, 40), (1040, 30), (975, 80), (930, 160), (962, 196), (1003, 228), (1045, 254), (1110, 258), (1140, 160)]] as [[(CGFloat, CGFloat)]] { c.addPath(spline(e)); c.fillPath() }
}

// 4. 머리
let jaw: [(CGFloat, CGFloat)] = [(540, 470), (585, 512), (630, 552), (690, 580), (760, 596), (840, 604), (915, 596), (985, 576), (1040, 545), (1080, 508), (1120, 470)]
let headMask = mask(8) { c in
    let p = CGMutablePath(); p.move(to: CGPoint(x: 480, y: 20)); for j in jaw { p.addLine(to: CGPoint(x: j.0, y: j.1)) }
    p.addLine(to: CGPoint(x: 1200, y: 20)); p.closeSubpath(); c.addPath(p); c.fillPath()
}
save(times(times(cat, headMask), gone, invert: true), "head")

// 5. 몸통: 머리 뒤는 가슴 털로, 꼬리 뒤는 다리 털로 채운다
let tailTop: [(CGFloat, CGFloat)] = [(385, 1606), (430, 1622), (483, 1632), (540, 1642), (590, 1640), (640, 1624), (700, 1606), (760, 1600), (820, 1606), (850, 1625)]
var body = mirrored(cat, along: jaw.map { ($0.0, $0.1 + 6) }, up: true, depth: 150, jump: 10)
let neck = mask(10) { c in
    let p = CGMutablePath(); p.addPath(spline([(596, 600), (610, 520), (680, 470), (830, 450), (985, 470), (1058, 520), (1074, 600)], closed: false))
    p.addLine(to: CGPoint(x: 1300, y: 640)); p.addLine(to: CGPoint(x: 1300, y: 2000)); p.addLine(to: CGPoint(x: 100, y: 2000)); p.addLine(to: CGPoint(x: 100, y: 640))
    p.closeSubpath(); c.addPath(p); c.fillPath()
}
body = times(body, neck)
let legs = mirrored(cat, along: tailTop, up: false, depth: 62, jump: 6)
let under = mask(5) { c in
    c.addPath(spline(tailTop.map { ($0.0, $0.1 - 8) } + tailTop.reversed().map { ($0.0, $0.1 + 48) })); c.fillPath()
}
for i in 0..<N * N where under[i] > 0 { for q in 0..<3 { body.p[i * 4 + q] += (legs.p[i * 4 + q] - body.p[i * 4 + q]) * under[i] } }
save(body, "body")

// 6. 꼬리: 왼쪽 굽이를 축으로 끝이 까딱인다
let tail = area([(330, 1535), (376, 1560), (392, 1602), (450, 1624), (540, 1640), (592, 1638), (645, 1621), (705, 1603), (765, 1598), (815, 1612), (840, 1650), (826, 1690), (780, 1722),
                 (690, 1778), (580, 1812), (400, 1780), (260, 1730), (225, 1650), (270, 1560)], 7)
save(times(cat, tail), "tail")

// 7. 감은 눈: 눈 아래 털을 옮겨 덮고 감은 선을 그린다
var lid = Layer(p: [Float](repeating: 0, count: N * N * 4))
let lidMask = mask(5) { c in for e in eyeShapes { c.addPath(spline(e)); c.setLineWidth(13); c.drawPath(using: .fillStroke) } }
for y in 0..<N - 62 { for x in 0..<N {
    let i = y * N + x; guard lidMask[i] > 0 else { continue }
    let f = ((y + 58) * N + x) * 4
    for q in 0..<3 { lid.p[i * 4 + q] = cat.p[f + q] * 1.12 + 0.012 }
    lid.p[i * 4 + 3] = lidMask[i]
} }
let closed: [[(CGFloat, CGFloat)]] = [[(692, 362), (710, 378), (732, 387), (753, 386), (772, 380)], [(979, 358), (963, 373), (942, 380), (921, 380), (902, 378)]]
func line(_ dy: CGFloat, _ w: CGFloat, _ blur: CGFloat) -> Mask { mask(blur) { c in for l in closed { c.addPath(spline(l.map { ($0.0, $0.1 + dy) }, closed: false)); c.setLineWidth(w); c.strokePath() } } }
let bulge = line(-13, 13, 7), dark = line(0, 5, 1.3), glint = line(6, 2.5, 1.6)
for i in 0..<N * N {
    let c: [Float] = [0.36, 0.29, 0.25]
    for q in 0..<3 {
        var v = lid.p[i * 4 + q]
        v += (c[q] - v) * bulge[i] * 0.42; v += (0.025 - v) * dark[i]; v += (c[q] * 1.25 - v) * glint[i] * 0.4
        lid.p[i * 4 + q] = v
    }
    lid.p[i * 4 + 3] = max(lid.p[i * 4 + 3], dark[i])
}
save(lid, "eyes-closed")

// 8. 오려내며 잘린 수염 끝을 사진의 방향대로 잇는다
let w = photoContext()
for (a, b, m) in [((700, 497), (445, 540), (575, 503)), ((695, 514), (458, 583), (580, 535)), ((700, 532), (440, 627), (575, 565)), ((690, 548), (502, 664), (570, 590)),
                  ((960, 490), (1190, 497), (1080, 484)), ((965, 505), (1215, 558), (1095, 508)), ((968, 520), (1162, 622), (1090, 545))] as [((CGFloat, CGFloat), (CGFloat, CGFloat), (CGFloat, CGFloat))] {
    func at(_ t: CGFloat) -> CGPoint { let u = 1 - t; return CGPoint(x: u * u * a.0 + 2 * u * t * m.0 + t * t * b.0, y: u * u * a.1 + 2 * u * t * m.1 + t * t * b.1) }
    for s in 0..<60 { // 시작은 투명하게, 끝은 가늘게
        let t = CGFloat(s) / 60
        w.setStrokeColor(CGColor(srgbRed: 0.95, green: 0.92, blue: 0.86, alpha: min(1, t * 2.2) * 0.9)); w.setLineWidth(3.6 * (1 - t * 0.6))
        w.setLineCap(.butt); w.move(to: at(t)); w.addLine(to: at(t + 1.1 / 60)); w.strokePath()
    }
}
save(read(w), "whiskers")
