import SwiftUI

struct ModelsView: View {
    let store: AppStore
    @State private var search = ""

    private var filteredModels: [ModelInfo] {
        guard !search.isEmpty else { return store.models }
        return store.models.filter { $0.namespaced.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        if !store.runtimeState.isRunning {
            ContentUnavailableView("프록시가 실행 중이 아닙니다", systemImage: "cpu", description: Text("모델을 관리하려면 프록시를 먼저 시작하세요."))
        } else {
            VStack(spacing: 0) {
                List {
                    Section("노출 모델") {
                        ForEach(filteredModels) { model in
                            ModelRow(model: model) { enabled in
                                Task { await store.setModelEnabled(model, enabled: enabled) }
                            }
                        }
                    }
                    if let subagents = store.subagentModels {
                        Section("서브에이전트 모델 · 최대 5개") {
                            ForEach(subagents.available, id: \.self) { name in
                                Toggle(name, isOn: Binding(
                                    get: { subagents.chosen.contains(name) },
                                    set: { enabled in Task { await store.setSubagentModel(name, enabled: enabled) } }
                                ))
                                .disabled(!subagents.chosen.contains(name) && subagents.chosen.count >= 5)
                            }
                        }
                    }
                }
                .listStyle(.inset)
                .searchable(text: $search, prompt: "모델 검색")
            }
        }
    }
}

private struct ModelRow: View {
    let model: ModelInfo
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(model.namespaced).font(.headline)
                HStack(spacing: 8) {
                    if let context = model.contextWindow { Text("컨텍스트 \(DisplayFormatters.number(context))") }
                    if let efforts = model.reasoningEfforts, !efforts.isEmpty { Text(efforts.joined(separator: " · ")) }
                    if model.native == true { Text("Native") }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { !model.disabled }, set: onToggle))
                .labelsHidden()
        }
        .padding(.vertical, 5)
    }
}
