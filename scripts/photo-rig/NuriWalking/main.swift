// 누리(말티푸)의 걷는 자세. 좌표는 빨간 스웨터를 입고 걷는 사진(2000×1500) 기준이다. 사진은 왼쪽을 보므로 좌우를 뒤집어 저장한다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/NuriWalking/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/nuri-walking
import AppKit

N = 1240; X0 = 480; Y0 = 60; OUT = 1000
/// 확대해서 잰 좌표(1.25배)를 사진 좌표로
func at(_ p: Points) -> Points { p.map { ($0.0 / 1.25 + 500, $0.1 / 1.25 + 220) } }
func saveFlipped(_ l: Layer, _ name: String) {
    var o = l
    for y in 0..<N { for x in 0..<N { for q in 0..<4 { o.p[(y * N + x) * 4 + q] = l.p[(y * N + N - 1 - x) * 4 + q] } } }
    save(o, name)
}

let base = cutout()
var dog = read(base)
let raw = dog
let inside = depth(base, 7)
dog = extendColors(dog, inside: inside, from: 0.93, reach: 9)
let edge = smoothAlpha(base, 3)
for i in 0..<N * N { dog.p[i * 4 + 3] = edge[i] }
let near = depth(base, 13)

// 1. 다리. 윗부분은 스웨터 속에 들어가므로, 가려진 곳까지 다리털 색을 늘려 그린다
struct Leg { let name: String, upper: Points, lower: Points, knee: (CGFloat, CGFloat), radius: CGFloat, top: CGFloat }
let legs = [
    Leg(name: "fore-far", upper: [(385, 830), (545, 830), (500, 915), (432, 988), (358, 1035), (238, 1035), (250, 978), (300, 928), (362, 885)],
        lower: [(238, 1035), (358, 1035), (330, 1095), (312, 1155), (270, 1190), (208, 1212), (158, 1195), (158, 1160), (205, 1125), (232, 1070)], knee: (299, 1035), radius: 57, top: 922),
    Leg(name: "fore-near", upper: [(695, 880), (845, 880), (836, 1000), (838, 1085), (702, 1085), (704, 1000)],
        lower: [(702, 1085), (838, 1085), (832, 1140), (805, 1220), (772, 1258), (690, 1268), (622, 1255), (602, 1215), (640, 1178), (690, 1138)], knee: (770, 1085), radius: 66, top: 1005),
    Leg(name: "hind-far", upper: [(950, 690), (1150, 690), (1102, 810), (1088, 890), (1096, 935), (990, 935), (989, 850), (968, 780)],
        lower: [(988, 930), (1098, 935), (1094, 956), (1050, 1015), (1022, 1060), (985, 1080), (900, 1097), (858, 1094), (862, 1045), (915, 1018), (970, 975)], knee: (1043, 932), radius: 51, top: 790),
    Leg(name: "hind-near", upper: [(1155, 630), (1392, 610), (1362, 760), (1366, 850), (1390, 912), (1386, 935), (1292, 935), (1250, 862), (1190, 782)],
        lower: [(1290, 930), (1388, 930), (1372, 985), (1374, 1060), (1362, 1118), (1300, 1126), (1246, 1112), (1246, 1082), (1280, 1055), (1304, 1000)], knee: (1338, 930), radius: 48, top: 705),
]
for l in legs {
    let k = at([l.knee])[0], r = l.radius / 1.25, disc = CGRect(x: k.0 - r, y: k.1 - r, width: r * 2, height: r * 2), top = at([(0, l.top)])[0].1
    let whole = mask(0) { c in for p in [l.upper, l.lower] { c.addPath(spline(at(p))); c.fillPath() } }
    // 이 다리의 털만 남긴 그림에서 색을 바깥으로 늘린다
    let only = context(N), b = only.data!.assumingMemoryBound(to: UInt8.self), s = base.data!.assumingMemoryBound(to: UInt8.self)
    for i in 0..<N * N where whole[i] > 0.5 && CGFloat(i / N + Y0) > top { for q in 0..<4 { b[i * 4 + q] = s[i * 4 + q] } }
    let deep = depth(only, 5)
    var fur = raw
    for i in 0..<N * N { fur.p[i * 4 + 3] = Float(b[i * 4 + 3]) / 255 }
    fur = extendColors(fur, inside: deep, from: 0.9, reach: 16)
    func part(_ p: Points) -> Layer {
        let m = mask(1.8) { c in c.addPath(spline(at(p))); c.fillPath(); c.fillEllipse(in: disc) }
        var o = fur
        for i in 0..<N * N { o.p[i * 4 + 3] = m[i] * (CGFloat(i / N + Y0) > top + 14 ? max(edge[i], 0) : 1) }
        return o
    }
    saveFlipped(part(l.upper), l.name + "-upper"); saveFlipped(part(l.lower), l.name + "-lower")
}

// 2. 꼬리
let tail = area(at([(925, 330), (935, 250), (985, 208), (1040, 168), (1100, 126), (1148, 96), (1158, 42), (1212, 42), (1242, 82), (1300, 110), (1348, 90), (1368, 120), (1376, 200), (1352, 285), (1335, 340), (1150, 345)]), 3)
// 스웨터 색이 섞이지 않게 꼬리털만 남겨 색을 늘린다
do {
    let only = context(N), b = only.data!.assumingMemoryBound(to: UInt8.self), s = base.data!.assumingMemoryBound(to: UInt8.self)
    for i in 0..<N * N where tail[i] > 0.5 && Float(s[i * 4]) < Float(s[i * 4 + 1]) * 1.32 { for q in 0..<4 { b[i * 4 + q] = s[i * 4 + q] } }
    var fur = raw
    for i in 0..<N * N { fur.p[i * 4 + 3] = Float(b[i * 4 + 3]) / 255 }
    fur = extendColors(fur, inside: depth(only, 4), from: 0.9, reach: 14)
    for i in 0..<N * N { fur.p[i * 4 + 3] = edge[i] * tail[i] }
    saveFlipped(fur, "tail")
}

// 3. 몸통: 소매와 밑단 아래의 다리, 꼬리를 뺀다
let sweater = polygon(at([(-60, -200), (-60, 860), (340, 868), (368, 884), (430, 908), (500, 916), (585, 893), (640, 885), (660, 940), (690, 992), (730, 1003), (790, 985), (850, 920), (872, 870), (866, 806),
                          (960, 782), (1040, 756), (1100, 730), (1165, 690), (1250, 693), (1340, 674), (1385, 640), (1500, 620), (1500, 330), (1335, 318), (1262, 284), (1150, 289), (1000, 293), (925, 302), (870, 290), (870, -200)]), 1.6)
let body = times(dog, sweater)
let cheek: Points = [(700, -200), (560, 200), (548, 330), (572, 420), (570, 500), (552, 560), (500, 622), (428, 664), (360, 640), (250, 640), (-80, 640), (-80, -200)]
let headMask = polygon(at(cheek), 3.5)
saveFlipped(times(body, headMask), "head")
let front = polygon(at([(-80, -200), (-80, 700), (330, 640), (430, 600), (470, 500), (470, 200), (560, -200)]), 6), rest = rim(polygon(at([(300, 100), (580, 100), (580, 700), (300, 700)]), 3), near)
saveFlipped(times(times(body, front, invert: true), rest, invert: true), "body")

// 4. 감은 눈
var lid = Layer(p: [Float](repeating: 0, count: N * N * 4))
closedEye(&lid, dog, eye: at([(200, 420), (208, 403), (222, 402), (236, 418), (240, 436), (224, 442), (208, 436)]), from: (28, 46), line: at([(198, 424), (208, 436), (222, 441), (240, 437)]), width: 4)
saveFlipped(lid, "eyes-closed")
