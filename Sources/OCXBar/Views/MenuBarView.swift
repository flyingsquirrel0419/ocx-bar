import AppKit
import SwiftUI

struct MenuBarView: View {
    let store: AppStore
    @Environment(\.openWindow) private var openWindow
    @State private var confirmingServiceInstall = false
    @State private var confirmingStop = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: store.runtimeState.symbol)
                    .font(.title2)
                    .foregroundStyle(store.runtimeState.isRunning ? .green : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.runtimeState.title).font(.headline)
                    Text("\(store.versionText) · \(store.defaultProviderText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if store.installation == nil {
                Text("OCX를 먼저 설치해야 합니다.")
                    .font(.callout)
                Button("설치 명령 복사") { store.copyInstallCommand() }
                Button("다시 찾기") { Task { await store.rediscover() } }
            } else {
                HStack {
                    Button("시작") {
                        if store.status?.serviceInstalled == true {
                            Task { await store.startProxy() }
                        } else {
                            confirmingServiceInstall = true
                        }
                    }
                    .disabled(store.runtimeState.isRunning || store.isBusy)
                    Button("재시작") { Task { await store.runCommand(["restart"], label: "프록시 재시작") } }
                        .disabled(!store.runtimeState.isRunning || store.isBusy)
                    Button("중지") { confirmingStop = true }
                        .disabled(!store.runtimeState.isRunning || store.isBusy)
                }
                Button("모델 동기화") { Task { await store.runCommand(["sync"], label: "모델 동기화") } }
                    .disabled(!store.runtimeState.isRunning || store.isBusy)
            }

            Divider()
            Button("관리 창 열기") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut(",")
            Button("OCX Bar 종료") { NSApplication.shared.terminate(nil) }
        }
        .padding(14)
        .frame(width: 300)
        .task { store.startMonitoring() }
        .confirmationDialog("백그라운드 서비스를 설치할까요?", isPresented: $confirmingServiceInstall) {
            Button("서비스 설치 및 시작") { Task { await store.startProxy() } }
            Button("취소", role: .cancel) {}
        } message: {
            Text("OCX Bar는 ocx service install을 실행합니다.")
        }
        .confirmationDialog("프록시를 중지할까요?", isPresented: $confirmingStop) {
            Button("중지 및 Native Codex 복원", role: .destructive) {
                Task { await store.runCommand(["stop"], label: "프록시 중지") }
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("ocx stop은 프록시를 중지하고 Native Codex 설정을 복원합니다.")
        }
    }
}
