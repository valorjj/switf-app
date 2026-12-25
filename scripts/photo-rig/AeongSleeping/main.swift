// 애옹이의 몸을 말고 자는 자세. 좌표는 스크래처에서 자는 사진(2000×1333) 기준이다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/AeongSleeping/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/aeong-sleeping
import AppKit

N = 1920; X0 = 95; Y0 = -852; OUT = 1200

// 1. 배경 제거. 노란 조명과 꼬리에 비친 파란빛을 뺀다
let base = cutout()
var cat = toned(read(base), power: 1.0, gain: [0.92, 0.98, 1.04], bluest: 0.92)
printTone(cat)
cat = extendColors(cat, inside: depth(base, 7), from: 0.93, reach: 9)
let edge = smoothAlpha(base, 4)
// 꼬리와 다리 사이의 틈은 메우고, 귀 밑에 딸려 온 스크래처는 자른다. 사진 끝에서 잘린 귀는 끝을 둥글린다
let gap = area([(615, 826), (680, 832), (740, 842), (735, 858), (680, 858), (620, 845)], 3)
let scrap = polygon([(1838, 912), (1852, 896), (1880, 880), (1930, 872), (1968, 868), (1984, 858), (1990, 845), (1980, 826), (1960, 806), (2040, 780), (2040, 960), (1838, 960)], 2)
for i in 0..<N * N {
    for q in 0..<3 { cat.p[i * 4 + q] += ([0.20, 0.16, 0.12][q] - cat.p[i * 4 + q]) * gap[i] * 0.8 }
    cat.p[i * 4 + 3] = max(edge[i], gap[i]) * (1 - scrap[i])
}
save(cat, "body")

// 2. 귀와 꼬리. 몸 쪽 그림은 그대로 두고 그 위에서 살짝 들썩인다
save(times(cat, area([(1682, 546), (1700, 530), (1750, 512), (1800, 505), (1842, 530), (1842, 580), (1810, 632), (1770, 665), (1742, 690), (1720, 660), (1700, 600)], 4)), "ear")
save(times(cat, area([(330, 690), (420, 735), (520, 790), (620, 838), (740, 850), (850, 846), (890, 880), (880, 940), (800, 990), (650, 990), (500, 950), (360, 880), (280, 780)], 8)), "tail")
