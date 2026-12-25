// 애옹이의 엎드린 자세. 좌표는 매트리스에 엎드린 사진(2000×1500) 기준이다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/AeongLying/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/aeong-lying
import AppKit

N = 1560; X0 = 260; Y0 = -324; OUT = 1200

// 1. 배경 제거, 역광 보정
let base = cutout()
var cat = toned(read(base), power: 0.58, gain: [1.0, 0.98, 0.94])
printTone(cat)
cat = extendColors(cat, inside: depth(base, 7), from: 0.94, reach: 9, brighter: 1.0)
let edge = smoothAlpha(base, 4)
for i in 0..<N * N { cat.p[i * 4 + 3] = edge[i] }

// 2. 귀
let earL: Points = [(575, 210), (630, 208), (665, 245), (698, 305), (706, 336), (688, 356), (650, 358), (615, 372), (585, 380), (572, 340), (578, 270)]
let earR: Points = [(935, 250), (890, 250), (850, 275), (812, 325), (796, 352), (815, 372), (850, 376), (885, 392), (912, 402), (926, 360), (934, 300)]
save(times(cat, area(earL, 4)), "ear-left"); save(times(cat, area(earR, 4)), "ear-right")
let gone = mask(4) { c in
    for e in [[(560, 190), (650, 190), (690, 260), (701, 312), (670, 332), (630, 338), (600, 350), (560, 350)],
              [(950, 230), (870, 235), (812, 300), (806, 338), (835, 352), (870, 358), (900, 368), (950, 370)]] as [Points] { c.addPath(spline(e)); c.fillPath() }
}

// 3. 머리
let jaw: Points = [(520, 500), (560, 520), (572, 556), (600, 592), (638, 630), (675, 660), (712, 670), (750, 662), (790, 650), (850, 632), (905, 600), (942, 560), (958, 515), (952, 465), (934, 420), (922, 385), (926, 340)]
let headMask = polygon([(500, 180)] + jaw + [(960, 260), (960, 180)], 4)
save(times(times(cat, headMask), gone, invert: true), "head")

// 4. 몸통: 머리에 가린 곳과 꼬리 끝에 가린 곳을 둘레 털로 채운다
let hidden = polygon([(400, 100), (400, 470), (556, 500), (590, 540), (660, 580), (740, 580), (820, 550), (880, 500), (896, 430), (895, 370), (915, 322), (915, 100)], 4)
let tailTop: Points = [(1296, 905), (1330, 868), (1375, 845), (1430, 832), (1490, 826), (1545, 812), (1590, 786)]
var body = covered(cat, headMask, reach: 12)
let haunch = mirrored(body, along: tailTop, up: false, depth: 80, jump: 6)
let under = mask(5) { c in c.addPath(spline(tailTop.map { ($0.0, $0.1 - 5) } + tailTop.reversed().map { ($0.0, $0.1 + 62) })); c.fillPath() }
for i in 0..<N * N where under[i] > 0 { for q in 0..<3 { body.p[i * 4 + q] += (haunch.p[i * 4 + q] - body.p[i * 4 + q]) * under[i] } }
let below = polygon([(1270, 921), (1330, 915), (1420, 908), (1520, 902), (1560, 960), (1270, 1000)], 3)
save(times(times(body, hidden, invert: true), below, invert: true), "body")

// 5. 꼬리 끝
save(times(cat, area([(1285, 910), (1318, 866), (1372, 838), (1430, 824), (1490, 819), (1545, 804), (1600, 775), (1650, 800), (1650, 880), (1600, 925), (1500, 945), (1400, 955), (1320, 950)], 5)), "tail")

// 6. 감은 눈
var lid = Layer(p: [Float](repeating: 0, count: N * N * 4))
eyelid(&lid, cat, eye: [(631, 478), (640, 460), (657, 453), (675, 460), (683, 480), (676, 500), (658, 505), (640, 496)], line: [(627, 476), (640, 491), (656, 498), (672, 499), (686, 494)], width: 5)
eyelid(&lid, cat, eye: [(773, 500), (780, 482), (800, 474), (820, 480), (828, 498), (818, 516), (798, 522), (780, 516)], line: [(768, 508), (784, 515), (801, 516), (818, 508), (831, 492)], width: 5)
save(lid, "eyes-closed")
