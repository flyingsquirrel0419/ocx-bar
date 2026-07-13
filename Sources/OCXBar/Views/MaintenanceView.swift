import SwiftUI

struct MaintenanceView: View {
    @Bindable var store: AppStore
    @State private var confirmingRestore = false
    @State private var confirmingServiceRemoval = false
    @State private var confirmingShimRemoval = false
    @State private var confirmingHistoryRecovery = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                executableSettings
                behaviorSettings
                maintenanceActions
                serviceActions
                commandOutput
            }
            .padding(24)
        }
        .confirmationDialog("Native Codex 설정으로 복원할까요?", isPresented: $confirmingRestore) {
            Button("복원", role: .destructive) { Task { await store.runCommand(["restore"], label: "Native Codex 복원") } }
            Button("취소", role: .cancel) {}
        }
        .confirmationDialog("백그라운드 서비스를 제거할까요?", isPresented: $confirmingServiceRemoval) {
            Button("서비스 제거", role: .destructive) { Task { await store.runCommand(["service", "uninstall"], label: "서비스 제거") } }
            Button("취소", role: .cancel) {}
        }
        .confirmationDialog("Codex 자동 시작 shim을 제거할까요?", isPresented: $confirmingShimRemoval) {
            Button("shim 제거", role: .destructive) { Task { await store.runCommand(["codex-shim", "uninstall"], label: "shim 제거") } }
            Button("취소", role: .cancel) {}
        }
        .confirmationDialog("레거시 이력을 복구할까요?", isPresented: $confirmingHistoryRecovery) {
            Button("이력 복구") { Task { await store.runCommand(["recover-history", "--legacy-openai"], label: "레거시 이력 복구") } }
            Button("취소", role: .cancel) {}
        }
    }

    private var executableSettings: some View {
        GroupBox("OCX 실행 파일") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField("자동 탐색 또는 사용자 지정 경로", text: $store.customExecutablePath)
                        .textFieldStyle(.roundedBorder)
                    Button("적용") { Task { await store.saveCustomExecutablePath(store.customExecutablePath) } }
                    Button("자동 탐색") { Task { await store.saveCustomExecutablePath("") } }
                }
                Text(store.installation?.executableURL.path ?? "설치된 ocx를 찾지 못했습니다.")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .padding(.vertical, 6)
        }
    }

    private var behaviorSettings: some View {
        GroupBox("자동 실행") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("로그인 시 OCX Bar 실행", isOn: Binding(
                    get: { store.launchAtLogin },
                    set: { store.setLaunchAtLogin($0) }
                ))
                if let settings = store.settings {
                    Toggle("Codex 실행 시 프록시 자동 시작", isOn: Binding(
                        get: { settings.codexAutoStart },
                        set: { value in Task { await store.setCodexAutoStart(value) } }
                    ))
                    .disabled(!store.runtimeState.isRunning)
                }
                Text("OCX Bar는 사용자가 바꿀 때만 기존 service와 shim 설정을 변경합니다.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
        }
    }

    private var maintenanceActions: some View {
        GroupBox("동기화 및 진단") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button("Ensure") { Task { await store.runCommand(["ensure"], label: "프록시 및 설정 확인") } }
                    Button("모델 Sync") { Task { await store.runCommand(["sync"], label: "모델 동기화") } }
                    Button("Sync Cache") { Task { await store.runCommand(["sync-cache"], label: "모델 캐시 동기화") } }
                    Button("Doctor") { Task { await store.runCommand(["doctor"], label: "환경 진단", timeout: 120) } }
                    Spacer()
                    Button("OCX 업데이트") { Task { await store.updateOCX() } }
                        .buttonStyle(.borderedProminent)
                }
                .disabled(store.installation == nil || store.isBusy)
            }
            .padding(.vertical, 6)
        }
    }

    private var serviceActions: some View {
        GroupBox("서비스와 Codex 연결") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button("서비스 설치/갱신") { Task { await store.runCommand(["service", "install"], label: "서비스 설치") } }
                    Button("서비스 상태") { Task { await store.runCommand(["service", "status"], label: "서비스 상태 확인") } }
                    Button("서비스 제거", role: .destructive) { confirmingServiceRemoval = true }
                }
                HStack {
                    Button("Codex shim 설치") { Task { await store.runCommand(["codex-shim", "install"], label: "shim 설치") } }
                    Button("Codex shim 상태") { Task { await store.runCommand(["codex-shim", "status"], label: "shim 상태 확인") } }
                    Button("Codex shim 제거", role: .destructive) { confirmingShimRemoval = true }
                }
                Divider()
                HStack {
                    Button("Native Codex 복원", role: .destructive) { confirmingRestore = true }
                    Button("프록시로 다시 연결") { Task { await store.runCommand(["restore", "back"], label: "프록시 다시 연결") } }
                    Button("레거시 이력 복구") { confirmingHistoryRecovery = true }
                }
            }
            .disabled(store.installation == nil || store.isBusy)
            .padding(.vertical, 6)
        }
    }

    @ViewBuilder
    private var commandOutput: some View {
        if !store.commandOutput.isEmpty {
            GroupBox("최근 명령 출력") {
                ScrollView(.horizontal) {
                    Text(store.commandOutput)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 220)
                .padding(.vertical, 6)
            }
        }
    }
}
