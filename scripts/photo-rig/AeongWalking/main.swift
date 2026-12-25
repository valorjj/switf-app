// 애옹이의 걷는 자세. 비스듬히 내려다본 걷는 사진(1500×2000)의 몸을 옆모습으로 펴고,
// 흔들려 번진 얼굴과 앞다리는 앉은 사진 두 장(옆을 보는 사진, 정면 사진)에서 가져온다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/AeongWalking/main.swift -o /tmp/rig && /tmp/rig <걷는 사진> Resources/Characters/aeong-walking <옆을 보는 사진> <정면 사진> <엎드린 사진>
import AppKit

N = 1260; OUT = 1000
let target = (70, -170)

// 털색과 털결의 기준이 되는 사진
X0 = 0; Y0 = 640
let coat = toned(read(cutout(args[4])), power: 0.92, gain: [1.0, 1.0, 1.0])
X0 = 640; Y0 = 60
let flank = read(cutout(args[5]))

// 1. 몸을 10도 돌리고 비스듬한 만큼 세워 옆모습으로 편다. 아래 좌표는 모두 편 뒤의 것이다
X0 = 450; Y0 = 200
let photo = cutout().makeImage()!
let base = context(N)
base.interpolationQuality = .high
base.translateBy(x: 570, y: 450); base.concatenate(CGAffineTransform(a: 1.1, b: 0.26, c: 0, d: 1, tx: 0, ty: 0)); base.rotate(by: 10 * .pi / 180)
base.translateBy(x: -550, y: -610); base.draw(photo, in: CGRect(x: 0, y: 0, width: N, height: N))
(X0, Y0) = target
var cat = read(base)
do {
    let soft = read(blurred(base, 1.6)) // 어두운 곳의 노이즈
    for i in 0..<N * N where soft.p[i * 4 + 3] > 0.98 { for q in 0..<3 { cat.p[i * 4 + q] = soft.p[i * 4 + q] } }
}
cat = matched(cat, like: coat)
do { // 번져서 사라진 털결을 엎드린 사진의 옆구리에서 가져와 입힌다. 옆구리를 거울처럼 이어 붙여 전체를 덮는다
    let hair = detail(flank, 5)
    func fold(_ v: Int, _ n: Int) -> Int { let m = v % (2 * n); return m < n ? m : 2 * n - 1 - m }
    for y in 0..<N { for x in 0..<N {
        let h = hair[(390 + fold(y, 380)) * N + 420 + fold(x, 480)] // 사진의 (1060, 450)에서 480×380
        for q in 0..<3 { cat.p[(y * N + x) * 4 + q] *= max(0.6, min(1.35, 1 + (h - 1) * 0.45 * (1 - step(870, 910, Float(y + Y0))))) } // 발에는 입히지 않는다
    } }
}
cat = extendColors(cat, inside: depth(base, 7), from: 0.93, reach: 10)
let edge = smoothAlpha(base, 4)
for i in 0..<N * N { cat.p[i * 4 + 3] = edge[i] }

/// 무릎을 원으로 맞물려 굽혀도 모서리가 튀어나오지 않는다
func leg(_ l: Layer, _ name: String, upper: Points, lower: Points, knee: (CGFloat, CGFloat), radius: CGFloat, fade: (Float, Float)) {
    let disc = CGRect(x: knee.0 - radius, y: knee.1 - radius, width: radius * 2, height: radius * 2)
    var top = times(l, mask(2.5) { c in c.addPath(spline(upper)); c.fillPath(); c.fillEllipse(in: disc) })
    for i in 0..<N * N { top.p[i * 4 + 3] *= step(fade.0, fade.1, Float(i / N + Y0)) }
    save(top, name + "-upper")
    save(times(l, mask(2.5) { c in c.addPath(spline(lower)); c.fillPath(); c.fillEllipse(in: disc) }), name + "-lower")
}

// 2. 뒷다리
leg(cat, "hind-far", upper: [(320, 760), (460, 760), (450, 860), (425, 905), (345, 905), (335, 840)], lower: [(342, 900), (426, 900), (424, 970), (470, 985), (480, 1020), (440, 1060), (380, 1060), (350, 980)],
    knee: (384, 902), radius: 40, fade: (770, 800))
leg(cat, "hind-near", upper: [(455, 740), (620, 740), (612, 830), (590, 880), (590, 920), (500, 930), (480, 885), (462, 820)], lower: [(498, 905), (586, 900), (606, 945), (650, 975), (695, 990), (690, 1035), (620, 1060), (570, 1030), (520, 970)],
    knee: (545, 908), radius: 46, fade: (750, 840))

// 3. 꼬리
save(times(cat, area([(215, 120), (320, 110), (380, 200), (450, 400), (450, 450), (400, 480), (330, 480), (270, 430), (260, 300)], 6)), "tail")

// 4. 몸통: 다리와 꼬리, 원래 얼굴을 뺀다
let trunk = polygon([(270, 445), (300, 408), (350, 398), (420, 402), (470, 300), (900, 300), (960, 440), (1000, 500), (1010, 600), (1005, 690), (990, 745), (980, 800), (960, 855), (920, 886), (860, 900), (800, 900), (740, 880), (670, 870), (600, 874), (540, 856), (480, 856), (430, 850), (365, 838), (330, 838), (270, 700)], 3.5)
let face = polygon([(985, 470), (1060, 440), (1060, 760), (990, 760), (985, 640)], 8)
save(times(covered(cat, face, reach: 16), trunk), "body")

// 5. 얼굴: 옆을 보는 앉은 사진을 좌우로 뒤집어 얹는다
X0 = 0; Y0 = 40
let side = cutout(args[3])
var head = toned(read(side), power: 0.92, gain: [1.0, 1.0, 1.0])
head = extendColors(head, inside: depth(side, 7), from: 0.93, reach: 10)
let sideEdge = smoothAlpha(side, 3)
let jaw: Points = [(250, 60), (250, 560), (335, 572), (385, 594), (430, 616), (480, 628), (530, 620), (590, 598), (650, 566), (700, 524), (738, 470), (750, 420), (742, 370), (745, 330), (800, 300), (800, 60)]
let chin = polygon(jaw, 6)
for i in 0..<N * N { head.p[i * 4 + 3] = sideEdge[i] * chin[i] }
func onBody(_ l: Layer) -> Layer { placed(l, (540, 400), to: (1022, 582), target: target, scale: 0.63, flip: true) }
save(onBody(head), "head")
var lid = Layer(p: [Float](repeating: 0, count: N * N * 4))
eyelid(&lid, head, eye: [(366, 390), (376, 364), (396, 358), (414, 370), (418, 392), (404, 410), (382, 408)], line: [(362, 392), (376, 404), (394, 409), (412, 406), (422, 398)], width: 7)
eyelid(&lid, head, eye: [(526, 398), (536, 370), (560, 360), (586, 366), (598, 386), (586, 408), (558, 418), (536, 412)], line: [(516, 402), (540, 412), (564, 412), (586, 402), (602, 384)], width: 7)
save(onBody(lid), "eyes-closed")

// 6. 앞다리: 정면 사진의 두 앞다리
X0 = 0; Y0 = 780
let front = cutout(args[4])
var legs = toned(read(front), power: 0.92, gain: [1.0, 1.0, 1.0])
legs = extendColors(legs, inside: depth(front, 7), from: 0.93, reach: 10)
let frontEdge = smoothAlpha(front, 3)
let near = polygon([(335, 1380), (505, 1380), (502, 1600), (500, 1730), (530, 1770), (535, 1880), (350, 1880), (365, 1760), (368, 1650), (350, 1500)], 3)
let far = polygon([(700, 1460), (850, 1460), (835, 1600), (816, 1730), (840, 1780), (840, 1850), (685, 1850), (680, 1740), (694, 1620)], 3)
var nearLeg = legs, farLeg = legs
for i in 0..<N * N {
    nearLeg.p[i * 4 + 3] = frontEdge[i] * near[i]; farLeg.p[i * 4 + 3] = frontEdge[i] * far[i]
    for q in 0..<3 { farLeg.p[i * 4 + q] *= 0.72 } // 뒤쪽 다리는 그늘지게
}
nearLeg = placed(nearLeg, (445, 1868), to: (858, 1052), target: target, scale: 0.56)
farLeg = placed(farLeg, (762, 1838), to: (905, 1036), target: target, scale: 0.56)
(X0, Y0) = target
leg(nearLeg, "fore-near", upper: [(780, 740), (930, 740), (920, 860), (900, 955), (818, 955), (800, 860)], lower: [(816, 955), (902, 955), (930, 1000), (930, 1080), (790, 1080), (790, 1000)], knee: (857, 955), radius: 38, fade: (795, 915))
leg(farLeg, "fore-far", upper: [(840, 780), (980, 780), (970, 860), (947, 945), (865, 945), (855, 860)], lower: [(864, 945), (948, 945), (975, 990), (975, 1070), (835, 1070), (840, 990)], knee: (905, 945), radius: 37, fade: (850, 890))
