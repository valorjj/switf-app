// 걷는 자세. 좌표는 캣타워 위에 선 옆모습 사진(2000×1333) 기준이다.
// swiftc -O scripts/photo-rig/Common.swift scripts/photo-rig/Walking/main.swift -o /tmp/rig && /tmp/rig <사진> Resources/Characters/bori-walking
import AppKit

N = 1400; X0 = 330; Y0 = 40; OUT = 1000
typealias Points = [(CGFloat, CGFloat)]

// 1. 배경 제거, 역광 보정, 가장자리에 묻은 나뭇잎 색 지우기
let base = cutout()
var cat = read(base)
let inside = depth(base, 7)
for i in 0..<N * N where cat.p[i * 4 + 3] > 0 {
    let l = cat.p[i * 4] * 0.3 + cat.p[i * 4 + 1] * 0.6 + cat.p[i * 4 + 2] * 0.1
    let gain = l > 0.004 ? pow(l, 0.72) / l : 1
    let r = cat.p[i * 4] * gain * 1.01, b = cat.p[i * 4 + 2] * gain * 0.98
    let g = cat.p[i * 4 + 1] * gain, k = 1 - step(0.8, 0.999, inside[i])
    cat.p[i * 4] = r; cat.p[i * 4 + 1] = g + (min(g, (r + b) / 2 * 1.0) - g) * k; cat.p[i * 4 + 2] = b
}
cat = extendColors(cat, inside: inside, from: 0.93, reach: 9)
let edge = smoothAlpha(base, 4)
for i in 0..<N * N { cat.p[i * 4 + 3] = edge[i] }

// 2. 기지개 켜듯 솟은 등을 걷는 자세의 완만한 등선으로 눌러 편다: (x, 원래 윗선, 내릴 양)
let back: [(CGFloat, CGFloat, CGFloat)] = [(700, 545, 0), (740, 526, 8), (798, 455, 55), (883, 417, 84), (969, 393, 104), (1074, 407, 95), (1150, 445, 66), (1205, 502, 32), (1283, 538, 10), (1345, 570, 0)]
let hold: CGFloat = 860
do {
    let from = cat
    for x in Int(back.first!.0)...Int(back.last!.0) {
        let k = back.lastIndex { $0.0 <= CGFloat(x) }!; guard k + 1 < back.count else { continue }
        let t = (CGFloat(x) - back[k].0) / (back[k + 1].0 - back[k].0), e = t * t * (3 - 2 * t)
        let top = back[k].1 + (back[k + 1].1 - back[k].1) * t, down = back[k].2 + (back[k + 1].2 - back[k].2) * e, px = x - X0
        for y in Y0..<Int(hold) {
            let v = CGFloat(y), src = v < top + down ? v - down : top + (v - top - down) * (hold - top) / (hold - top - down)
            let a = max(0, min(CGFloat(N - 2), src - CGFloat(Y0))), row = Int(a), f = Float(a - CGFloat(row))
            for q in 0..<4 { cat.p[((y - Y0) * N + px) * 4 + q] = from.p[(row * N + px) * 4 + q] * (1 - f) + from.p[((row + 1) * N + px) * 4 + q] * f }
        }
    }
}

// 눌러 편 뒤 남은 굴곡은 직접 그린 등선으로 정리하고 짧은 털을 얹는다
do {
    let line: Points = [(668, 566), (705, 545), (750, 528), (810, 515), (880, 508), (970, 507), (1060, 511), (1140, 520), (1210, 535), (1275, 553), (1335, 578)]
    let below = mask(1.6) { c in
        let p = CGMutablePath(); p.addPath(spline(line, closed: false))
        p.addLine(to: CGPoint(x: 1335, y: 1400)); p.addLine(to: CGPoint(x: 668, y: 1400)); p.closeSubpath()
        c.addPath(p); c.fillPath(); fringe(c, line, side: -1, length: 8, seed: 81)
    }
    // 등 구간에서만 새 윤곽을 쓰고, 색은 안쪽 털색을 위로 늘려 채운다
    for x in 690..<1322 {
        let k = line.lastIndex { $0.0 <= CGFloat(x) }!, t = (CGFloat(x) - line[k].0) / (line[k + 1].0 - line[k].0)
        let y0 = Int(line[k].1 + (line[k + 1].1 - line[k].1) * t) - Y0, px = x - X0
        let blend = min(1, Float(min(x - 690, 1321 - x)) / 24)
        for y in max(0, y0 - 130)..<(y0 + 26) {
            let i = (y * N + px) * 4, from = ((y0 + 26 + max(0, min(24, (y0 + 26 - y) / 2))) * N + px) * 4, k2 = step(Float(y0 + 26), Float(y0 + 2), Float(y))
            for q in 0..<3 { cat.p[i + q] += (cat.p[from + q] - cat.p[i + q]) * k2 * blend }
            cat.p[i + 3] += (below[i / 4] - cat.p[i + 3]) * blend
        }
    }
}

// 말린 꼬리 안쪽의 배경 틈과 뒷발에 붙은 매트 조각을 도려내고, 꼬리에 비친 나뭇잎 색을 뺀다
let scraps = mask(2) { c in
    for s in [[(482, 524), (502, 534), (530, 557), (562, 584), (594, 604), (588, 652), (566, 626), (538, 600), (506, 570)],
              [(1003, 1165), (1036, 1176), (1052, 1220), (1030, 1226), (1013, 1209)]] as [Points] { c.addPath(spline(s)); c.fillPath() }
}
for y in 0..<N { for x in 0..<N {
    let i = (y * N + x) * 4
    cat.p[i + 3] *= 1 - scraps[i / 4]
    let k = (1 - step(340, 415, Float(x))) * (1 - step(610, 660, Float(y))) // 꼬리만. 엉덩이는 건드리지 않는다
    guard k > 0 else { continue }
    let r = cat.p[i], g = cat.p[i + 1], b = cat.p[i + 2], l = r * 0.35 + g * 0.35 + b * 0.3
    let dim = l > 0.26 ? (0.26 + (l - 0.26) * 0.35) / l : 1 // 역광으로 빛나는 테두리를 누른다
    cat.p[i] += (max(r, l * 1.04) * dim - r) * k; cat.p[i + 1] += (min(g, l * 0.975) * dim - g) * k; cat.p[i + 2] += (min(max(b, l * 0.84), l * 0.96) * dim - b) * k
} }

// 3. 다리: 무릎을 원으로 맞물려 굽혀도 모서리가 튀어나오지 않는다
struct Leg { let name: String, upper: Points, lower: Points, knee: (CGFloat, CGFloat), radius: CGFloat }
let legs = [
    Leg(name: "hind-far", upper: [(722, 860), (872, 860), (866, 1000), (826, 1085), (816, 1118), (748, 1118), (745, 1030), (726, 950)],
        lower: [(747, 1118), (817, 1118), (824, 1190), (832, 1260), (858, 1300), (842, 1327), (763, 1324), (748, 1250)], knee: (782, 1118), radius: 35),
    Leg(name: "hind-near", upper: [(862, 840), (1034, 840), (1022, 980), (996, 1070), (990, 1115), (886, 1115), (877, 1050), (864, 980)],
        lower: [(886, 1115), (990, 1115), (1000, 1165), (1028, 1222), (1084, 1252), (1084, 1298), (988, 1300), (928, 1222), (894, 1160)], knee: (938, 1115), radius: 52),
    Leg(name: "fore-far", upper: [(1072, 880), (1152, 880), (1152, 1010), (1149, 1130), (1067, 1130), (1068, 1060), (1078, 960)],
        lower: [(1068, 1130), (1149, 1130), (1147, 1190), (1180, 1225), (1172, 1264), (1095, 1264), (1075, 1215)], knee: (1108, 1130), radius: 40),
    Leg(name: "fore-near", upper: [(1138, 830), (1284, 830), (1264, 960), (1249, 1070), (1245, 1120), (1155, 1120), (1144, 1040), (1134, 940)],
        lower: [(1155, 1120), (1245, 1120), (1247, 1180), (1277, 1212), (1320, 1228), (1318, 1280), (1223, 1284), (1188, 1240), (1163, 1175)], knee: (1200, 1120), radius: 45),
]
for l in legs {
    let disc = CGRect(x: l.knee.0 - l.radius, y: l.knee.1 - l.radius, width: l.radius * 2, height: l.radius * 2)
    // 위쪽은 몸통에 스며들게 흐리고, 무릎 쪽은 또렷하게
    let soft = mask(10) { c in c.addPath(spline(l.upper)); c.fillPath(); c.fillEllipse(in: disc) }
    let crisp = mask(2.5) { c in c.addPath(spline(l.upper)); c.fillPath(); c.fillEllipse(in: disc) }
    var upper = cat
    for i in 0..<N * N { let k = step(Float(l.knee.1 - 190), Float(l.knee.1 - 90), Float(i / N + Y0)); upper.p[i * 4 + 3] *= soft[i] * (1 - k) + crisp[i] * k }
    save(upper, l.name + "-upper")
    save(times(cat, mask(2.5) { c in c.addPath(spline(l.lower)); c.fillPath(); c.fillEllipse(in: disc) }), l.name + "-lower")
}

// 4. 몸통과 꼬리
let trunk = mask(9) { c in
    let p = CGMutablePath()
    p.addPath(spline([(690, 930), (740, 972), (800, 986), (865, 972), (940, 988), (1010, 962), (1050, 930), (1100, 925), (1145, 948), (1205, 968), (1262, 948), (1300, 925), (1360, 905)], closed: false))
    p.addLine(to: CGPoint(x: 1800, y: 905)); p.addLine(to: CGPoint(x: 1800, y: 0)); p.addLine(to: CGPoint(x: 300, y: 0)); p.addLine(to: CGPoint(x: 300, y: 930)); p.closeSubpath()
    c.addPath(p); c.fillPath()
}
let tailOff = area([(330, 360), (600, 380), (690, 470), (700, 560), (690, 690), (560, 720), (330, 720)], 7)
save(times(times(cat, trunk), tailOff, invert: true), "body")
save(times(cat, area([(330, 360), (600, 370), (700, 450), (762, 520), (772, 600), (735, 672), (650, 690), (560, 720), (330, 720)], 9)), "tail")
