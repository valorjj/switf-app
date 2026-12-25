import MongleCore
import SwiftUI

struct WidgetView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 2) {
            Spacer(minLength: 0)
            Group {
                if model.showsCalendar { CalendarCard(date: model.now) } else { clock }
            }
            .background(Bubble().fill(Theme.paper))
            .overlay(Bubble().stroke(Theme.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round)))
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: bubbleAlignment)
            CharacterView(model: model)
                .frame(width: model.figure.width, height: model.figure.width)
                .frame(height: model.figure.height, alignment: .bottom)
        }
        .foregroundStyle(Theme.ink)
        .padding(6)
        .frame(width: model.baseSize.width, height: model.baseSize.height)
        .scaleEffect(model.scale)
        .frame(width: model.baseSize.width * model.scale, height: model.baseSize.height * model.scale)
        .environment(\.locale, Locale(identifier: "ko_KR"))
    }

    private var bubbleAlignment: Alignment {
        switch model.character?.rig.bubble {
        case .left: model.facing(at: model.now) < 0 ? .trailing : .leading
        case .right: model.facing(at: model.now) < 0 ? .leading : .trailing
        case nil: .center
        }
    }

    private var clock: some View {
        VStack(spacing: 0) {
            Text(Format.clock(model.now))
                .font(Theme.font(32)).monospacedDigit()
            if let line = model.statusLine {
                Text(line).font(Theme.font(14)).monospacedDigit()
            }
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 18)
    }
}

struct CalendarCard: View {
    let date: Date

    var body: some View {
        let cal = Calendar.current
        let today = cal.component(.day, from: date)
        let days = MonthGrid.days(for: date)
        VStack(spacing: 4) {
            Text("\(cal.component(.month, from: date))월 \(today)일 \(["일", "월", "화", "수", "목", "금", "토"][cal.component(.weekday, from: date) - 1])요일")
                .font(Theme.font(18))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(23), spacing: 2), count: 7), spacing: 1) {
                // 날짜 칸(0부터)과 ID가 겹치지 않게 음수를 쓴다.
                ForEach(-7..<0, id: \.self) { n in
                    let i = n + 7
                    Text(String(Array("일월화수목금토")[i])).font(Theme.font(10)).foregroundStyle(i == 0 ? Theme.accent : Theme.ink.opacity(0.7))
                }
                ForEach(days.indices, id: \.self) { i in
                    Text(days[i].map(String.init) ?? "")
                        .font(Theme.font(11))
                        .frame(width: 21, height: 21)
                        .background { if days[i] == today { Circle().fill(Theme.accent.opacity(0.55)) } }
                }
            }
        }
        .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 20)
    }
}

/// 아래 가운데에 꼬리가 달린 말풍선.
struct Bubble: Shape {
    func path(in r: CGRect) -> Path {
        let b = r.maxY - 10, k: CGFloat = 18, m = r.midX
        var p = Path()
        p.move(to: CGPoint(x: r.minX + k, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: b), radius: k)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: b), tangent2End: CGPoint(x: r.minX, y: b), radius: k)
        p.addLine(to: CGPoint(x: m + 9, y: b))
        p.addQuadCurve(to: CGPoint(x: m - 3, y: r.maxY), control: CGPoint(x: m + 5, y: b + 7))
        p.addQuadCurve(to: CGPoint(x: m - 8, y: b), control: CGPoint(x: m - 3, y: b + 5))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: b), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: k)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: k)
        p.closeSubpath()
        return p
    }
}
