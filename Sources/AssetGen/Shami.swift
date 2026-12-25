import AppKit

/// 샴고양이 "샤미". 사용자가 키우는 고양이 사진에서 잰 비율과 색을 쓴다.
func shamiParts() -> [(String, CGImage)] {
    let black = rgb(0x15110F), seal = rgb(0x2B1F1A), brown = rgb(0x5E4434)
    let tan = rgb(0xC4AB92), cream = rgb(0xE9DCCB), light = rgb(0xFAF5EC)
    func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    func S(_ a: [(CGFloat, CGFloat)], closed: Bool = true) -> CGPath { Fur.spline(a.map { P($0.0, $0.1) }, closed: closed) }
    func fill(_ c: CGContext, _ color: CGColor) { c.setFillColor(color); c.fill(CGRect(x: 0, y: 0, width: 800, height: 800)) }
    let all = CGPath(rect: CGRect(x: 0, y: 0, width: 800, height: 800), transform: nil)
    /// 선을 따라 번지는 음영
    func shadeLine(_ c: CGContext, _ p: CGPath, _ w: CGFloat, _ color: CGColor, _ blur: CGFloat) {
        soft(c, p.copy(strokingWithWidth: w, lineCap: .round, lineJoin: .round, miterLimit: 1), color, blur: blur)
    }
    func fadeTop(_ c: CGContext, _ y0: CGFloat, _ y1: CGFloat) {
        c.setBlendMode(.destinationIn)
        gradient(c, all, [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 1)], [0, 1], from: P(0, y0), to: P(0, y1))
        c.setBlendMode(.normal)
    }

    // MARK: 꼬리
    let tail = Fur.image { c in
        let mid: [(CGFloat, CGFloat, CGFloat)] = [(285, 706, 27), (215, 732, 27), (142, 722, 26), (94, 668, 25), (82, 596, 24), (96, 530, 22), (94, 482, 20), (66, 446, 13)]
        var l: [CGPoint] = [], r: [CGPoint] = [], g: [(CGFloat, CGFloat, CGFloat)] = []
        for (i, m) in mid.enumerated() {
            let a = mid[max(0, i - 1)], b = mid[min(mid.count - 1, i + 1)]
            let t = atan2(b.1 - a.1, b.0 - a.0)
            l.append(P(m.0 + sin(t) * m.2, m.1 - cos(t) * m.2)); r.append(P(m.0 - sin(t) * m.2, m.1 + cos(t) * m.2))
            g.append((m.0, m.1, t * 180 / .pi))
        }
        let shape = Fur.spline(l + r.reversed())
        Fur.layer(c, shape, seed: 11, density: 0.7, length: 11, contrast: 0.22, base: { b in
            gradient(b, all, [rgb(0x43302A), rgb(0x241A17), rgb(0x171210)], [0, 0.3, 1], from: P(290, 720), to: P(90, 470))
            shadeLine(b, Fur.spline(l, closed: false), 10, rgb(0x5A463E), 16)
            shadeLine(b, Fur.spline(r, closed: false), 12, rgb(0x0C0908), 14)
        }, flow: Fur.flow(g))
    }

    // MARK: 몸통과 다리
    func paw(_ c: CGContext, _ x: CGFloat, _ y: CGFloat) { // 발가락 골
        c.setStrokeColor(rgb(0x0F0A09))
        for dx: CGFloat in [-14, 1, 15] { stroke(c, path(x + dx, y - 13, [[x + dx + 3, y - 5, x + dx + 1, y + 2]], close: false), 1.8) }
        for dx: CGFloat in [-20, -6, 8, 21] { soft(c, oval(x + dx, y - 14, 4.5, 3), rgb(0x6A5045), blur: 7) }
    }
    let legFlow = Fur.flow([(480, 420, 80), (540, 560, 92), (550, 700, 88), (580, 745, 30)])
    func legColor(_ b: CGContext, _ top: CGFloat) {
        gradient(b, all, [tan, rgb(0x8A6A54), brown, seal, black], [0, 0.22, 0.42, 0.68, 1], from: P(0, top), to: P(0, 765))
    }
    let body = Fur.image { c in
        // 뒤쪽 앞다리
        Fur.layer(c, S([(570, 420), (628, 420), (642, 500), (634, 600), (630, 690), (654, 720), (657, 744), (630, 752), (598, 748), (590, 690), (584, 600), (566, 520)]),
                  seed: 21, density: 0.8, length: 7.5, base: { b in
            legColor(b, 425); soft(b, S([(560, 400), (592, 420), (600, 600), (600, 760), (560, 760)]), rgb(0x1A1210), blur: 34)
        }, flow: legFlow)
        paw(c, 632, 746)
        // 뒷발
        Fur.layer(c, S([(380, 742), (430, 734), (462, 722), (494, 722), (516, 736), (518, 756), (492, 766), (440, 766), (370, 764)]),
                  seed: 22, density: 0.9, length: 6, base: { b in
            fill(b, seal); soft(b, oval(482, 730, 22, 7), rgb(0x6E5346), blur: 14); soft(b, oval(450, 766, 90, 8), black, blur: 10)
        }, flow: { _ in 0.1 })
        paw(c, 492, 762)
        // 몸통
        let torso = S([(606, 215), (626, 285), (640, 365), (630, 440), (606, 505), (560, 575), (520, 650), (482, 722), (400, 752), (300, 756), (238, 732), (210, 655), (216, 560), (250, 460), (306, 376), (372, 318), (420, 280), (438, 222), (510, 170)])
        Fur.layer(c, torso, seed: 23, density: 0.5, length: 15, width: 1.2, contrast: 0.1, base: { b in
            fill(b, cream)
            // 가슴은 흰 크림색, 등과 옆구리는 짙은 갈색이 구름처럼 얼룩진다
            soft(b, S([(440, 260), (400, 320), (430, 430), (450, 540), (470, 640), (440, 740), (300, 770), (190, 740), (190, 560), (240, 430), (330, 330), (410, 270)]), rgb(0xB5947D), blur: 60)
            shadeLine(b, S([(432, 235), (412, 290), (360, 332), (298, 392), (244, 478), (212, 580), (212, 690)], closed: false), 70, rgb(0x7C5D49), 60)
            shadeLine(b, S([(428, 262), (366, 322), (302, 382), (246, 468), (210, 575), (208, 690)], closed: false), 24, rgb(0x4E3629), 36)
            var q = Fur.Random(s: 505)
            for _ in 0..<150 {
                let t = q.next(), side = q.next(), x = 402 - 178 * t + side * 95, y = 320 + 300 * t + side * 30
                let n = q.range(12, 30)
                var turn = CGAffineTransform(translationX: x, y: y).rotated(by: 2.05 + q.range(-0.35, 0.35))
                let blot = CGPath(ellipseIn: CGRect(x: -n, y: -4, width: n * 2, height: q.range(5, 10)), transform: &turn)
                soft(b, blot, (q.next() > 0.38 + side * 0.25 ? rgb(0x4B3428) : rgb(0xC9AD96)).copy(alpha: q.range(0.16, 0.42) * (1 - side * 0.4))!, blur: 9)
            }
            soft(b, S([(560, 250), (620, 320), (628, 410), (590, 490), (540, 440), (505, 340), (510, 270)]), light, blur: 36)
            soft(b, S([(470, 500), (530, 490), (600, 520), (590, 620), (480, 640)]), rgb(0x9A7E68), blur: 60)
            // 어깨와 갈비뼈의 입체감
            shadeLine(b, S([(470, 330), (440, 400), (455, 480), (480, 530)], closed: false), 18, rgb(0x8A6A54), 36)
            soft(b, oval(520, 385, 34, 60), light, blur: 44)
            // 허벅지
            shadeLine(b, S([(318, 520), (385, 508), (446, 545), (470, 615), (458, 690), (430, 735)], closed: false), 15, rgb(0x5A4032), 26)
            soft(b, oval(368, 625, 60, 66), rgb(0xC9AD97), blur: 56)
            soft(b, oval(330, 720, 90, 18), rgb(0xD2BBA6), blur: 34)
            soft(b, S([(462, 560), (500, 560), (505, 740), (455, 740), (478, 640)]), rgb(0x6B4F3E), blur: 26)
            soft(b, oval(350, 756, 110, 9), rgb(0x6A4E3E), blur: 22)
            // 턱 아래 그림자
            soft(b, oval(530, 262, 74, 16), rgb(0x9C8472), blur: 34)
        }, flow: Fur.flow([(560, 270, 85), (610, 380, 95), (585, 480, 110), (500, 300, 100), (430, 290, 128), (340, 400, 125), (260, 520, 112), (230, 640, 95), (270, 735, 35),
                           (380, 460, 110), (490, 450, 95), (400, 570, 60), (340, 620, 80), (440, 640, 75), (500, 580, 115), (420, 740, 10)]))
        var w = Fur.Random(s: 606)
        for _ in 0..<420 {
            let x = w.range(500, 622), y = w.range(275, 520), a = CGFloat.pi / 2 + (560 - x) / 260 + w.range(-0.35, 0.35), n = w.range(14, 27)
            c.setStrokeColor((w.next() > 0.4 ? rgb(0xFFFFFF) : rgb(0xBFA994)).copy(alpha: w.range(0.12, 0.4) * min(1, (545 - y) / 130))!)
            stroke(c, path(x, y, [[x + cos(a + 0.25) * n * 0.5, y + sin(a + 0.25) * n * 0.5, x + cos(a) * n, y + sin(a) * n]], close: false), w.range(0.8, 1.7))
        }
        // 앞쪽 앞다리. 위쪽은 어깨로 자연스럽게 사라진다
        Fur.layer(c, S([(470, 440), (500, 400), (556, 400), (584, 460), (580, 580), (573, 690), (596, 722), (600, 750), (562, 766), (512, 762), (500, 705), (494, 600), (470, 520)]),
                  seed: 24, density: 0.8, length: 8, contrast: 0.12, base: { b in
            gradient(b, all, [rgb(0xDCCAB6), rgb(0xAE927B), rgb(0x7E614C), rgb(0x4A3327), seal, black], [0, 0.14, 0.3, 0.5, 0.72, 1], from: P(0, 460), to: P(0, 765))
            shadeLine(b, S([(488, 560), (502, 610), (508, 700), (520, 760)], closed: false), 12, rgb(0x1C1311), 26)
            shadeLine(b, S([(562, 500), (553, 600), (546, 690)], closed: false), 6, rgb(0x6F5444), 22)
            fadeTop(b, 470, 640)
        }, flow: legFlow)
        paw(c, 556, 757)
    }

    // MARK: 머리. 눈높이가 0, 좌우 중심이 0
    let cx: CGFloat = 530, cy: CGFloat = 176, k: CGFloat = 1.02
    func h(_ x: CGFloat, _ y: CGFloat) -> CGPoint { P(cx + x * k, cy + y * k) }
    func HS(_ a: [(CGFloat, CGFloat)], _ m: CGFloat = 1, closed: Bool = true) -> CGPath { Fur.spline(a.map { h($0.0 * m, $0.1) }, closed: closed) }
    func HO(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath { oval(cx + x * k, cy + y * k, rx * k, ry * k) }

    func ear(_ m: CGFloat) -> CGImage {
        Fur.image { c in
            // 밑동이 넓고 끝이 둥글며 바깥선이 거의 수직이다
            let shape = HS([(82, 0), (83, -34), (90, -72), (93, -94), (90, -105), (81, -109), (69, -104), (48, -86), (30, -68), (14, -52), (24, -20), (50, 0)], m)
            Fur.layer(c, shape, seed: m > 0 ? 31 : 32, density: 1.1, length: 5, contrast: 0.2, base: { b in
                fill(b, rgb(0x17110F))
                soft(b, HS([(72, -28), (77, -56), (83, -92), (68, -88), (50, -70), (50, -40)], m), rgb(0x4A3936), blur: 12)
                soft(b, HS([(71, -48), (76, -68), (77, -88), (64, -80), (57, -62)], m), rgb(0x685856), blur: 14)
                soft(b, HS([(44, -30), (54, -56), (42, -62), (28, -46)], m), rgb(0x15100E), blur: 11)
            }, flow: { _ in m > 0 ? -1.2 : -1.95 })
            var r = Fur.Random(s: 77)
            for _ in 0..<26 {
                let t = r.next(), s = h((34 + 14 * t) * m, -56 + 24 * t), e = h((52 + 24 * t + r.range(-4, 4)) * m, -82 + 34 * t + r.range(-7, 7))
                c.setStrokeColor(rgb(0xB9A596).copy(alpha: r.range(0.15, 0.45))!)
                stroke(c, path(s.x, s.y, [[(s.x + e.x) / 2 + 5 * m, (s.y + e.y) / 2 + 5, e.x, e.y]], close: false), 0.8)
            }
        }
    }

    let head = Fur.image { c in
        // 넓고 둥근 얼굴, 빵빵한 볼, 짧은 턱
        let half: [(CGFloat, CGFloat)] = [(0, -66), (18, -65), (32, -52), (56, -36), (78, -22), (90, 4), (91, 28), (82, 51), (60, 69), (35, 79), (16, 82)]
        let shape = HS(half + [(0, 83)] + half.dropFirst().reversed().map { (-$0.0, $0.1) })
        Fur.layer(c, shape, seed: 41, density: 1.7, length: 7, width: 0.9, contrast: 0.15, base: { b in
            fill(b, rgb(0x59463A))
            soft(b, HO(0, -66, 34, 8), rgb(0x8B7261), blur: 14)
            for m: CGFloat in [-1, 1] {
                // 볼 가장자리는 따뜻한 갈색, 턱선으로 갈수록 크림색
                soft(b, HO(84 * m, 20, 10, 24), rgb(0x7A604E), blur: 18)
                soft(b, HS([(92, 34), (84, 56), (58, 76), (30, 88), (34, 74), (60, 58), (76, 40)], m), rgb(0xC4B09D), blur: 15)
                soft(b, HO(52 * m, -25, 17, 9), rgb(0x7C6656), blur: 14) // 눈썹 위 밝은 털
            }
            // 정수리에서 턱까지 이어지는 검은 가면
            soft(b, HS([(0, -68), (24, -62), (30, -36), (40, -17), (62, -12), (76, 4), (73, 28), (56, 46), (44, 62), (20, 72), (0, 74),
                        (-20, 72), (-44, 62), (-56, 46), (-73, 28), (-76, 4), (-62, -12), (-40, -17), (-30, -36), (-24, -62)]), rgb(0x1C1512), blur: 15)
            soft(b, HS([(0, -56), (13, -46), (18, -20), (56, -6), (60, 14), (40, 34), (32, 54), (0, 64), (-32, 54), (-40, 34), (-60, 14), (-56, -6), (-18, -20), (-13, -46)]), rgb(0x100C0B), blur: 13)
            // 콧대, 주둥이, 턱
            soft(b, HS([(-7, -14), (7, -14), (10, 14), (-10, 14)]), rgb(0x2C2321), blur: 9)
            for m: CGFloat in [-1, 1] {
                soft(b, HO(17 * m, 44, 13, 7), rgb(0x33271F), blur: 11)
                soft(b, HO(35 * m, -14, 14, 2.5), rgb(0x57453B), blur: 7)
                soft(b, HO(22 * m, 5, 3, 4), rgb(0x5C463B), blur: 5) // 눈물샘 쪽
            }
            soft(b, HO(0, 71, 24, 6), rgb(0x6A4C3B), blur: 9)
        }, flow: { p in
            let x = (p.x - cx) / k, y = (p.y - cy) / k
            return atan2(y - 22 + (abs(x) < 16 && y < 26 ? -30 : 0), x * 1.15)
        })
        // 귀와 눈 사이의 긴 털
        var r = Fur.Random(s: 303)
        for m: CGFloat in [-1, 1] {
            for _ in 0..<170 {
                let x = r.range(30, 78), y = r.range(-40, -14) + 6, a = -1.35 + (x - 30) / 42 * 0.95 + r.range(-0.2, 0.2), n = r.range(9, 20)
                let s = h(x * m, y), e = h((x + cos(a) * n) * m, y + sin(a) * n), q = h((x + cos(a - 0.25) * n * 0.5) * m, y + sin(a - 0.25) * n * 0.5)
                c.setStrokeColor((r.next() > 0.35 ? rgb(0x8F7767) : rgb(0x4A392E)).copy(alpha: r.range(0.2, 0.55))!)
                stroke(c, path(s.x, s.y, [[q.x, q.y, e.x, e.y]], close: false), r.range(0.6, 1.1))
            }
        }
        // 넓은 숯색 코
        let nose = HS([(-9, 17), (0, 15), (9, 17), (12, 27), (9, 32), (3, 36), (0, 37), (-3, 36), (-9, 32), (-12, 27)])
        radial(c, nose, [rgb(0x524B4C), rgb(0x2B2526), rgb(0x151011)], [0, 0.55, 1], center: h(0, 19), radius: 19)
        for m: CGFloat in [-1, 1] { shape_(c, HS([(4, 31), (8, 28), (11, 29), (8, 32)], m), rgb(0x050303)) }
        soft(c, HO(0, 27, 6, 1.2), rgb(0x8A8385), blur: 3)
    }

    func eye(_ c: CGContext, _ m: CGFloat) {
        // 작고, 윗눈꺼풀이 평평하게 덮인 눈
        let e = HS([(23.5, 3), (28, -4), (37, -8), (46, -7.5), (50.5, -4), (48, 4), (40, 9.5), (31, 9)], m)
        soft(c, e.copy(strokingWithWidth: 5, lineCap: .round, lineJoin: .round, miterLimit: 1), rgb(0x3F3029), blur: 4)
        shape_(c, e, rgb(0x0E0908))
        c.saveGState(); c.addPath(e); c.clip()
        let i = h(38.5 * m, 0)
        radial(c, HO(38.5 * m, 0, 12.5, 12.5), [rgb(0xA9C6DE), rgb(0x7FA5C8), rgb(0x54799F), rgb(0x24384F)], [0.2, 0.5, 0.82, 1], center: P(i.x, i.y + 3), radius: 13.5)
        var r = Fur.Random(s: 91) // 홍채 결
        for n in 0..<60 {
            let a = CGFloat(n) / 60 * 2 * .pi, r1 = r.range(8, 12)
            c.setStrokeColor((n % 2 == 0 ? rgb(0xD6E6F2) : rgb(0x3C5D80)).copy(alpha: 0.25)!)
            stroke(c, path(i.x + cos(a) * 5, i.y + sin(a) * 5, [[i.x + cos(a) * r1, i.y + sin(a) * r1]], close: false), 0.6)
        }
        shape_(c, HO(38.5 * m, -1, 3.2, 7.4), rgb(0x07070B))
        soft(c, HS([(22, -2), (34, -10), (52, -8), (37, -5.5)], m), rgb(0x060404), blur: 6)
        c.restoreGState()
        c.setStrokeColor(rgb(0x080504)); stroke(c, e, 1.9)
        shape_(c, HO(38.5 * m - 4, -3.2, 1.9, 1.8), rgb(0xF4FAFF))
    }
    func lid(_ c: CGContext, _ pts: [(CGFloat, CGFloat)]) {
        for m: CGFloat in [-1, 1] {
            shadeLine(c, HS(pts.map { ($0.0, $0.1 - 5) }, m, closed: false), 3, rgb(0x4A3A32), 6)
            c.setStrokeColor(rgb(0x050303)); stroke(c, HS(pts, m, closed: false), 2.6)
            c.setStrokeColor(rgb(0x86695A)); stroke(c, HS(pts.map { ($0.0, $0.1 + 2.3) }, m, closed: false), 1.1)
        }
    }
    func mouth(_ c: CGContext, _ lift: CGFloat) {
        for (w, col, dy) in [(2.2, rgb(0x050303), 0.0), (0.9, rgb(0x7D645A), 2.0)] as [(CGFloat, CGColor, CGFloat)] {
            c.setStrokeColor(col)
            if dy == 0 { stroke(c, HS([(0, 37), (0, 51)], closed: false), 1.7) }
            for m: CGFloat in [-1, 1] { stroke(c, HS([(0, 51 + dy), (7, 55 + dy), (15, 58 - lift * 0.5 + dy), (22 + lift * 0.4, 59 - lift + dy)], m, closed: false), w) }
        }
    }
    let whiskers = Fur.image { c in
        for m: CGFloat in [-1, 1] {
            for (x, y, ex, ey, b) in [(34, 40, 118, 38, -7), (36, 45, 132, 58, -9), (34, 49, 130, 76, -8), (32, 53, 116, 94, -7), (28, 56, 96, 106, -4),
                                      (30, -30, 52, -84, -4), (34, -28, 62, -78, -5)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
                let s = h(x * m, y), e = h(ex * m, ey), q = h((x + ex) / 2 * m, (y + ey) / 2 + b)
                let p = path(s.x, s.y, [[q.x, q.y, e.x, e.y]], close: false)
                c.setStrokeColor(rgb(0x4A3A32).copy(alpha: 0.3)!); stroke(c, p, 1.8)
                c.setStrokeColor(rgb(0xF7F0E4)); stroke(c, p, 1)
            }
        }
    }
    return [
        ("tail", tail), ("body", body), ("ear-left", ear(-1)), ("ear-right", ear(1)), ("head", head),
        ("eyes-open", Fur.image { eye($0, -1); eye($0, 1) }),
        ("eyes-closed", Fur.image { lid($0, [(23, 4), (31, 6), (41, 4), (51, -3)]) }),
        ("eyes-happy", Fur.image { lid($0, [(23, 5), (31, 0), (41, -2), (51, 0)]) }),
        ("mouth", Fur.image { mouth($0, 0) }), ("mouth-happy", Fur.image { mouth($0, 5) }),
        ("whiskers", whiskers),
    ]
}
private func shape_(_ c: CGContext, _ p: CGPath, _ color: CGColor) { shape(c, p, color, stroke: false) }
