// 몸을 말고 자는 자세. 좌표는 방석에서 자는 사진(1500×2000) 기준이다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/Sleeping/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/bori-sleeping
import AppKit

N = 1400; X0 = 12; Y0 = 230; OUT = 1000
typealias Points = [(CGFloat, CGFloat)]
func filled(_ shapes: [Points], _ blur: CGFloat) -> Mask { mask(blur) { c in for s in shapes { c.addPath(spline(s)); c.fillPath() } } }

// 1. 배경 제거. 실내라 어두운 털을 조금 밝힌다
let base = cutout()
var cat = read(base)
for i in 0..<N * N where cat.p[i * 4 + 3] > 0 {
    let l = cat.p[i * 4] * 0.3 + cat.p[i * 4 + 1] * 0.6 + cat.p[i * 4 + 2] * 0.1
    let gain = l > 0.004 ? pow(l, 0.8) / l : 1
    cat.p[i * 4] *= gain * 1.03; cat.p[i * 4 + 1] *= gain; cat.p[i * 4 + 2] *= gain * 0.96
}
cat = extendColors(cat, inside: depth(base, 7), from: 0.93, reach: 9)
let edge = smoothAlpha(base, 5)
for i in 0..<N * N { cat.p[i * 4 + 3] = edge[i] }

// 2. 귀
save(times(cat, area([(498, 560), (504, 498), (530, 482), (562, 496), (612, 550), (650, 598), (602, 612), (560, 640), (516, 654), (500, 620)], 5)), "ear-left")
save(times(cat, area([(822, 486), (790, 498), (740, 533), (700, 552), (706, 580), (735, 600), (768, 607), (782, 572), (802, 535)], 4)), "ear-right")
let gone = filled([[(484, 570), (494, 484), (535, 470), (576, 505), (612, 548), (606, 578), (560, 598), (525, 616), (488, 610)],
                   [(836, 478), (790, 488), (742, 524), (724, 548), (730, 570), (755, 583), (786, 580), (816, 530)]], 4)
save(times(cat, gone, invert: true), "body")

// 3. 꼬리 끝. 몸 쪽 그림은 그대로 두고 그 위에서 살짝 들썩인다
save(times(cat, area([(1000, 1296), (1069, 1236), (1193, 1150), (1262, 1062), (1312, 1005), (1382, 1060), (1390, 1150), (1320, 1255), (1200, 1355), (1098, 1436), (1030, 1400)], 9)), "tail")
