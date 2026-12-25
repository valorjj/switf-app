import MongleCore
import SwiftUI

struct CharacterView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24)) { context in
            if let c = model.character { figure(c, at: context.date) }
        }
    }

    private func figure(_ c: LoadedCharacter, at date: Date) -> some View {
        let t = date.timeIntervalSinceReferenceDate
        let happy = date < model.happyUntil || model.isDragging
        let face = c.rig.expression(at: t, happy: happy)
        let steps = model.walkTime(at: date)
        let celebrating = model.notice != nil
        let breath = sin(t * 2 * .pi / 3.4) * 0.012 * (c.rig.breath ?? 1)
        let since = date.timeIntervalSince(model.pokedAt)
        let squash = since >= 0 && since < 0.7 ? sin(since * 18) * exp(-since * 6) * 0.16 : 0
        let hop = celebrating ? abs(sin(t * 5)) * 14 : 0
        let tilt = model.isDragging ? sin(t * 7) * 7 : sin(t * 2 * .pi / 6.5) * 1.2 * (c.rig.tilt ?? 1)
        return ZStack {
            ForEach(c.rig.parts.indices, id: \.self) { i in
                let part = c.rig.parts[i]
                let a = part.anchor ?? [0.5, 0.5]
                let joint = part.joint.flatMap { c.rig.joints?[$0] }
                let j = joint?.anchor ?? [0.5, 0.5]
                Image(nsImage: c.images[i])
                    .resizable().interpolation(.high).scaledToFit()
                    .rotationEffect(.degrees(part.motion?.angle(at: part.motion?.gait == nil ? t : steps) ?? 0), anchor: UnitPoint(x: a[0], y: a[1]))
                    .rotationEffect(.degrees(joint?.motion.angle(at: joint?.motion.gait == nil ? t : steps) ?? 0), anchor: UnitPoint(x: j[0], y: j[1]))
                    .opacity(part.isVisible(in: face) ? 1 : 0)
            }
        }
        .scaleEffect(x: model.facing(at: date), y: 1)
        .scaleEffect(x: 1 - breath + squash, y: 1 + breath - squash, anchor: .bottom)
        .rotationEffect(.degrees(tilt), anchor: model.isDragging ? .top : .bottom)
        .offset(y: -hop)
    }
}
