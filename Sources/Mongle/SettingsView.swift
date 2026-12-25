import MongleCore
import SwiftUI
import UniformTypeIdentifiers

/// Xcode 없이 빌드하려고 @State 매크로 대신 쓴다.
@MainActor
final class SettingsState: ObservableObject {
    @Published var characters = CharacterStore.list()
    @Published var importing = false
    @Published var error: String?
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: SettingsState
    private let weekdays = [(2, "월"), (3, "화"), (4, "수"), (5, "목"), (6, "금"), (7, "토"), (1, "일")]

    var body: some View {
        Form {
            Section("캐릭터") {
                ForEach(state.characters, id: \.id) { c in
                    HStack {
                        Button { model.select(c.id) } label: {
                            Label(c.name, systemImage: model.character?.id == c.id ? "checkmark.circle.fill" : "circle")
                        }.buttonStyle(.plain)
                        Spacer()
                        if c.removable {
                            Button("삭제", role: .destructive) {
                                CharacterStore.remove(c.id)
                                state.characters = CharacterStore.list()
                                if model.character?.id == c.id { model.select(CharacterStore.defaultID) }
                            }
                        }
                    }
                }
                Button("이미지 또는 파츠 폴더 불러오기…") { state.importing = true }
                if let error = state.error { Text(error).foregroundStyle(.red) }
            }
            Section("크기") { Slider(value: $model.scale, in: 0.6...1.6).labelsHidden() }
            Section("퇴근시간") {
                ForEach(weekdays, id: \.0) { day, name in
                    HStack {
                        Toggle(name, isOn: Binding(
                            get: { model.schedule.minutes[day] != nil },
                            set: { model.schedule.minutes[day] = $0 ? 1080 : nil }))
                        if model.schedule.minutes[day] != nil {
                            DatePicker("", selection: time(day), displayedComponents: .hourAndMinute).labelsHidden()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 600)
        .fileImporter(isPresented: $state.importing, allowedContentTypes: [.image, .folder]) { result in
            do {
                let id = try CharacterStore.importItem(result.get())
                state.characters = CharacterStore.list()
                model.select(id)
                state.error = nil
            } catch { state.error = error.localizedDescription }
        }
    }

    private func time(_ day: Int) -> Binding<Date> {
        let midnight = Calendar.current.startOfDay(for: Date())
        return Binding(
            get: {
                let m = model.schedule.minutes[day] ?? 1080
                return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: midnight) ?? midnight
            },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                model.schedule.minutes[day] = (c.hour ?? 18) * 60 + (c.minute ?? 0)
            })
    }
}
