import SwiftUI

struct ProvidersView: View {
    let store: AppStore
    @State private var showingAddProvider = false
    @State private var deletingProvider: ProviderInfo?

    var body: some View {
        Group {
            if !store.runtimeState.isRunning {
                ContentUnavailableView("프록시가 실행 중이 아닙니다", systemImage: "network.slash", description: Text("공급자를 관리하려면 프록시를 먼저 시작하세요."))
            } else if store.providers.isEmpty {
                ContentUnavailableView("공급자 없음", systemImage: "network", description: Text("새 공급자를 추가하거나 새로 고침하세요."))
            } else {
                List(store.providers) { provider in
                    ProviderRow(
                        provider: provider,
                        isDefault: provider.name == store.status?.defaultProvider,
                        quota: store.quotas?.reports.first { $0.provider == provider.name },
                        onDefault: { Task { await store.setProviderDefault(provider.name) } },
                        onToggle: { Task { await store.setProviderDisabled(provider, disabled: !provider.disabled) } },
                        onOAuthLogin: { Task { await store.oauthLogin(provider: provider.name) } },
                        onOAuthLogout: { Task { await store.oauthLogout(provider: provider.name) } },
                        onDelete: { deletingProvider = provider }
                    )
                }
                .listStyle(.inset)
            }
        }
        .toolbar {
            ToolbarItem {
                Button { showingAddProvider = true } label: { Label("공급자 추가", systemImage: "plus") }
                    .disabled(!store.runtimeState.isRunning || store.isBusy)
            }
        }
        .sheet(isPresented: $showingAddProvider) {
            ProviderEditor { draft in
                Task { await store.addProvider(draft) }
            }
        }
        .confirmationDialog(
            "\(deletingProvider?.name ?? "") 공급자를 삭제할까요?",
            isPresented: Binding(get: { deletingProvider != nil }, set: { if !$0 { deletingProvider = nil } })
        ) {
            Button("삭제", role: .destructive) {
                if let provider = deletingProvider { Task { await store.deleteProvider(provider) } }
                deletingProvider = nil
            }
            Button("취소", role: .cancel) { deletingProvider = nil }
        } message: {
            Text("이 작업은 ocx 관리 API를 통해 공급자 구성을 변경합니다.")
        }
    }
}

private struct ProviderRow: View {
    let provider: ProviderInfo
    let isDefault: Bool
    let quota: ProviderQuotaResponse.Report?
    let onDefault: () -> Void
    let onToggle: () -> Void
    let onOAuthLogin: () -> Void
    let onOAuthLogout: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: provider.disabled ? "network.slash" : "network")
                .foregroundStyle(provider.disabled ? Color.secondary : Color.blue)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(provider.name).font(.headline)
                    if isDefault { Text("기본").font(.caption2).padding(.horizontal, 6).padding(.vertical, 2).background(.blue.opacity(0.15), in: Capsule()) }
                    if provider.hasApiKey { Image(systemName: "key.fill").font(.caption).foregroundStyle(.secondary) }
                }
                Text("\(provider.adapter) · \(provider.baseUrl)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let percent = quota?.quota?.fiveHourPercent {
                    Text("5시간 사용량 \(Int(percent))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Menu {
                if !isDefault && !provider.disabled { Button("기본 공급자로 설정", action: onDefault) }
                Button(provider.disabled ? "활성화" : "비활성화", action: onToggle)
                Divider()
                Button("OAuth 로그인", action: onOAuthLogin)
                Button("OAuth 로그아웃", action: onOAuthLogout)
                Divider()
                Button("삭제", role: .destructive, action: onDelete)
                    .disabled(isDefault)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
        }
        .padding(.vertical, 6)
    }
}

private struct ProviderEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ProviderDraft()
    let onSave: (ProviderDraft) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("공급자 추가").font(.title2.bold())
            Form {
                TextField("이름", text: $draft.name)
                Picker("어댑터", selection: $draft.adapter) {
                    Text("OpenAI Responses").tag("openai-responses")
                    Text("OpenAI Chat").tag("openai-chat")
                    Text("Anthropic").tag("anthropic")
                    Text("Google").tag("google")
                }
                TextField("Base URL", text: $draft.baseURL)
                TextField("기본 모델 (선택)", text: $draft.defaultModel)
                SecureField("API 키 (선택)", text: $draft.apiKey)
                Toggle("기본 공급자로 설정", isOn: $draft.setDefault)
            }
            HStack {
                Spacer()
                Button("취소") { dismiss() }
                Button("저장") { onSave(draft); draft.apiKey = ""; dismiss() }
                    .buttonStyle(.borderedProminent)
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty || URL(string: draft.baseURL) == nil)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}
