// 누리(말티푸)의 앉은 자세. 좌표는 줄무늬 옷을 입고 앉은 사진(2000×1500) 기준이다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/NuriSitting/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/nuri-sitting
import AppKit

N = 1300; X0 = 296; Y0 = 140; OUT = 1000

// 1. 배경, 목줄, 등을 받치던 사람 팔을 지운다
let base = cutout()
var dog = read(base)
let person = polygon([(1078, 610), (1086, 684), (1120, 724), (1149, 772), (1177, 829), (1203, 877), (1217, 910), (2100, 910), (2100, 560), (1100, 560)], 1.5)
let leash = polygon([(500, 60), (590, 100), (628, 196), (656, 262), (657, 300), (636, 300), (560, 200)], 2)
do {
    let b = base.data!.assumingMemoryBound(to: UInt8.self)
    for i in 0..<N * N { let k = (1 - person[i]) * (1 - leash[i]); for q in 0..<4 { b[i * 4 + q] = UInt8(Float(b[i * 4 + q]) * k) } }
}
dog = read(base)
let inside = depth(base, 7)
dog = extendColors(dog, inside: inside, from: 0.93, reach: 9)
let edge = smoothAlpha(base, 3)
for i in 0..<N * N { dog.p[i * 4 + 3] = edge[i] }
let near = depth(base, 13)

// 2. 귀: 위쪽을 축으로 팔랑거린다
let earR: Points = [(935, 285), (985, 268), (1040, 318), (1082, 400), (1090, 455), (1066, 500), (1010, 528), (935, 520), (900, 485), (915, 410), (945, 350)]
let earL: Points = [(655, 296), (620, 312), (598, 350), (596, 400), (612, 445), (650, 476), (688, 478), (690, 440), (676, 380), (664, 330)]
save(times(dog, area(earR, 7)), "ear-right"); save(times(dog, area(earL, 6)), "ear-left")
let shaved = zip(rim(area(earR, 2), near), rim(area(earL, 2), near)).map { max($0, $1) }

// 3. 머리와 몸통. 하네스 윗선에서 나누고, 목은 몸통에도 조금 남겨 틈을 가린다
let collar: Points = [(560, 566), (735, 572), (820, 586), (877, 591), (953, 584), (1001, 596), (1060, 570)]
let headMask = polygon([(400, 0)] + collar + [(1200, 0)], 4)
save(times(times(dog, headMask), shaved, invert: true), "head")
let hidden = polygon([(300, 0), (300, 520), (1250, 520), (1250, 0)], 8), neck = rim(polygon([(600, 480), (1100, 480), (1100, 592), (600, 575)], 3), near)
let tailCut = polygon([(1306, 1090), (1312, 1130), (1300, 1190), (1300, 1310), (1500, 1330), (1500, 1040), (1330, 1040)], 4)
save(times(times(times(dog, hidden, invert: true), neck, invert: true), tailCut, invert: true), "body")

// 4. 꼬리
// 자동으로 딴 윤곽이 각져 있어서, 털이 부드럽게 퍼지는 모양으로 다시 그린다
let upper: Points = [(1258, 1118), (1312, 1118), (1362, 1112), (1402, 1128), (1424, 1160)], lower: Points = [(1258, 1236), (1310, 1262), (1362, 1262), (1404, 1238), (1424, 1160)]
let plume = mask(2) { c in
    c.addPath(spline(upper + lower.dropLast().reversed())); c.fillPath()
    for s in 0..<3 { fringe(c, upper, side: -1, length: 26, seed: UInt64(91 + s)); fringe(c, lower, side: 1, length: 26, seed: UInt64(95 + s)) }
}
var tailLayer = dog
for i in 0..<N * N { tailLayer.p[i * 4 + 3] = plume[i] }
save(tailLayer, "tail")

// 5. 감은 눈
var lid = Layer(p: [Float](repeating: 0, count: N * N * 4))
closedEye(&lid, dog, eye: [(813, 318), (826, 303), (845, 300), (862, 312), (868, 328), (852, 342), (830, 340)], from: (22, 62), line: [(811, 321), (825, 333), (843, 337), (859, 334), (871, 325)], width: 5)
closedEye(&lid, dog, eye: [(695, 288), (702, 276), (713, 275), (723, 285), (722, 299), (710, 304), (698, 299)], from: (30, -56), line: [(693, 291), (702, 299), (713, 300), (725, 293)], width: 4)
save(lid, "eyes-closed")
