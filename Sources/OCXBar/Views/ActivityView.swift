import SwiftUI

struct ActivityView: View {
    let store: AppStore

    var body: some View {
        if !store.runtimeState.isRunning {
            ContentUnavailableView("프록시가 실행 중이 아닙니다", systemImage: "waveform.path.ecg", description: Text("활동 데이터는 실행 중인 관리 API에서 읽습니다."))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    usageSummary
                    debugControls
                    requestLog
                }
                .padding(24)
            }
        }
    }

    private var usageSummary: some View {
        GroupBox("최근 30일 사용량") {
            if let usage = store.usage {
                HStack(spacing: 28) {
                    UsageValue(label: "요청", value: DisplayFormatters.number(usage.summary.requests))
                    UsageValue(label: "입력 토큰", value: DisplayFormatters.number(usage.summary.inputTokens))
                    UsageValue(label: "출력 토큰", value: DisplayFormatters.number(usage.summary.outputTokens))
                    UsageValue(label: "전체 토큰", value: DisplayFormatters.number(usage.summary.totalTokens))
                    Spacer()
                }
                .padding(.vertical, 8)
            } else {
                Text("사용량 데이터가 없습니다.").foregroundStyle(.secondary)
            }
        }
    }

    private var debugControls: some View {
        GroupBox("디버그 기록") {
            if let debug = store.debugSettings {
                HStack(spacing: 24) {
                    Toggle("Provider 디버그", isOn: Binding(
                        get: { debug.enabled },
                        set: { value in Task { await store.setDebugFlag(\DebugSettings.enabled, enabled: value) } }
                    ))
                    Toggle("사용량 JSONL", isOn: Binding(
                        get: { debug.usage },
                        set: { value in Task { await store.setDebugFlag(\DebugSettings.usage, enabled: value) } }
                    ))
                    Toggle("Injection 디버그", isOn: Binding(
                        get: { debug.injection },
                        set: { value in Task { await store.setDebugFlag(\DebugSettings.injection, enabled: value) } }
                    ))
                    Spacer()
                }
                .padding(.vertical, 6)
            }
        }
    }

    private var requestLog: some View {
        GroupBox("최근 요청") {
            if store.logs.isEmpty {
                Text("기록된 요청이 없습니다.").foregroundStyle(.secondary).padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(store.logs.suffix(50).reversed()) { entry in
                        HStack(spacing: 12) {
                            Circle()
                                .fill((entry.status ?? 500) < 400 ? .green : .red)
                                .frame(width: 7, height: 7)
                            Text(DisplayFormatters.date(entry.timestamp)).frame(width: 70, alignment: .leading)
                            Text(entry.model).font(.body.monospaced()).lineLimit(1)
                            Text(entry.provider).foregroundStyle(.secondary)
                            Spacer()
                            if let duration = entry.durationMs { Text("\(Int(duration))ms").foregroundStyle(.secondary) }
                            Text(entry.status.map(String.init) ?? "—").frame(width: 34, alignment: .trailing)
                        }
                        .font(.caption)
                        .padding(.vertical, 7)
                        if entry.id != store.logs.last?.id { Divider() }
                    }
                }
            }
        }
    }
}

private struct UsageValue: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold))
        }
    }
}
