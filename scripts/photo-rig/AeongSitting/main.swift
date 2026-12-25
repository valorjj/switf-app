// 애옹이의 앉은 자세. 좌표는 정면 사진(1500×2000) 기준이고, 사진에 안 보이는 꼬리는 뒷모습 사진(1500×2000)에서 가져온다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/AeongSitting/main.swift -o /tmp/rig && /tmp/rig <정면 사진> Resources/Characters/aeong-sitting <뒷모습 사진>
import AppKit

N = 1860; X0 = -440; Y0 = 60; OUT = 900

// 1. 배경 제거. 왼뺨에 붙은 TV 테두리는 직접 그린 선으로 잘라 낸다
let base = cutout()
var cat = toned(read(base), power: 0.92, gain: [1.0, 1.0, 1.0])
let inside = depth(base, 8)
cat = extendColors(cat, inside: inside, from: 0.93, reach: 10)
let edge = smoothAlpha(base, 4)
let tv = polygon([(380, 380), (478, 380), (462, 402), (451, 430), (447, 470), (446, 520), (449, 560), (457, 590), (470, 612), (478, 640), (380, 640)], 2)
for i in 0..<N * N { cat.p[i * 4 + 3] = edge[i] * (1 - tv[i]) }

// 2. 귀
let earL: Points = [(455, 90), (510, 80), (560, 105), (612, 200), (640, 262), (618, 290), (580, 306), (540, 326), (505, 352), (478, 345), (462, 220)]
let earR: Points = [(950, 100), (890, 95), (830, 125), (790, 190), (748, 262), (762, 296), (800, 320), (840, 345), (875, 380), (915, 372), (945, 240)]
save(times(cat, area(earL, 6)), "ear-left"); save(times(cat, area(earR, 6)), "ear-right")
let gone = mask(5) { c in
    for e in [[(430, 60), (560, 60), (625, 180), (634, 236), (600, 262), (560, 276), (520, 296), (470, 306), (430, 300)],
              [(980, 70), (850, 70), (770, 170), (752, 240), (785, 280), (825, 300), (860, 322), (900, 336), (980, 330)]] as [Points] { c.addPath(spline(e)); c.fillPath() }
}

// 3. 머리
let jaw: Points = [(400, 600), (468, 618), (500, 650), (540, 684), (590, 708), (640, 718), (700, 712), (760, 694), (820, 668), (870, 640), (910, 606), (960, 575)]
let headMask = polygon([(380, 40)] + jaw + [(980, 40)], 6)
save(times(times(cat, headMask), gone, invert: true), "head")

// 4. 몸통: 머리에 가린 곳은 가슴 털색으로 덮고, 머리 밖으로 비어져 나오지 않게 위쪽을 둥글게 자른다
let shape = polygon([(300, 700), (470, 640), (500, 590), (560, 540), (640, 520), (740, 520), (830, 540), (890, 575), (915, 610), (1000, 660), (1100, 2000), (0, 2000), (0, 900)], 4)
save(times(covered(cat, headMask, reach: 14), shape), "body")

// 5. 감은 눈
var lid = Layer(p: [Float](repeating: 0, count: N * N * 4))
eyelid(&lid, cat, eye: [(520, 442), (535, 422), (562, 416), (588, 430), (598, 452), (592, 474), (570, 480), (540, 472)], line: [(516, 446), (534, 464), (558, 474), (580, 474), (602, 464)], width: 7)
eyelid(&lid, cat, eye: [(716, 474), (724, 446), (750, 430), (778, 434), (797, 454), (786, 480), (760, 494), (732, 492)], line: [(708, 474), (732, 484), (760, 484), (784, 472), (802, 450)], width: 7)
save(lid, "eyes-closed")

// 6. 꼬리: 뒷모습 사진에서 오려 몸 뒤 왼쪽 바닥으로 돌려 놓는다
X0 = -100; Y0 = 300
let from = cutout(args[3])
var tail = toned(read(from), power: 0.86, gain: [1.05, 0.99, 0.88])
tail = extendColors(tail, inside: depth(from, 6), from: 0.93, reach: 9)
let tailEdge = smoothAlpha(from, 3)
let cut = area([(560, 1530), (640, 1500), (740, 1500), (810, 1560), (790, 1640), (745, 1740), (640, 1840), (480, 1910), (330, 1910), (310, 1840), (360, 1770), (520, 1700), (560, 1640)], 4)
for i in 0..<N * N { tail.p[i * 4 + 3] = tailEdge[i] * cut[i] }
save(placed(tail, (690, 1560), to: (330, 1590), target: (-440, 60), scale: 0.92, degrees: 38), "tail")
