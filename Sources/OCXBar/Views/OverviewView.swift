import SwiftUI

struct OverviewView: View {
    let store: AppStore
    @State private var confirmingStop = false
    @State private var confirmingInstall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if store.installation == nil {
                    NotInstalledView(store: store)
                } else {
                    statusHeader
                    metrics
                    quickActions
                    installationDetails
                }
            }
            .padding(24)
        }
        .confirmationDialog("백그라운드 서비스를 설치할까요?", isPresented: $confirmingInstall) {
            Button("설치 및 시작") { Task { await store.startProxy() } }
            Button("취소", role: .cancel) {}
        } message: {
            Text("설치된 ocx의 service install 명령을 실행합니다.")
        }
        .confirmationDialog("프록시를 중지할까요?", isPresented: $confirmingStop) {
            Button("중지 및 Native Codex 복원", role: .destructive) {
                Task { await store.runCommand(["stop"], label: "프록시 중지") }
            }
            Button("취소", role: .cancel) {}
        }
    }

    private var statusHeader: some View {
        HStack(spacing: 14) {
            Image(systemName: store.runtimeState.symbol)
                .font(.system(size: 36))
                .foregroundStyle(store.runtimeState.isRunning ? .green : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(store.runtimeState.title).font(.title2.bold())
                Text(store.installation?.executableURL.path ?? "")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer()
            if store.isBusy { ProgressView().controlSize(.small) }
        }
    }

    private var metrics: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            MetricCard(title: "OCX 버전", value: store.versionText, icon: "shippingbox")
            MetricCard(title: "기본 공급자", value: store.defaultProviderText, icon: "network")
            MetricCard(title: "포트", value: store.health?.port.map(String.init) ?? store.status?.listen?.port.map(String.init) ?? "—", icon: "point.3.connected.trianglepath.dotted")
            MetricCard(title: "가동 시간", value: DisplayFormatters.duration(store.health?.uptime), icon: "clock")
            MetricCard(title: "30일 요청", value: store.usage.map { DisplayFormatters.number($0.summary.requests) } ?? "—", icon: "arrow.up.arrow.down")
            MetricCard(title: "30일 토큰", value: store.usage.map { DisplayFormatters.number($0.summary.totalTokens) } ?? "—", icon: "number")
        }
    }

    private var quickActions: some View {
        GroupBox("빠른 작업") {
            HStack(spacing: 10) {
                Button("시작", systemImage: "play.fill") {
                    if store.status?.serviceInstalled == true { Task { await store.startProxy() } }
                    else { confirmingInstall = true }
                }
                .disabled(store.runtimeState.isRunning || store.isBusy)
                Button("재시작", systemImage: "arrow.clockwise") {
                    Task { await store.runCommand(["restart"], label: "프록시 재시작") }
                }
                .disabled(!store.runtimeState.isRunning || store.isBusy)
                Button("모델 동기화", systemImage: "arrow.triangle.2.circlepath") {
                    Task { await store.runCommand(["sync"], label: "모델 동기화") }
                }
                .disabled(!store.runtimeState.isRunning || store.isBusy)
                Spacer()
                Button("중지 및 Native 복원", systemImage: "stop.fill", role: .destructive) {
                    confirmingStop = true
                }
                .disabled(!store.runtimeState.isRunning || store.isBusy)
            }
            .padding(.vertical, 6)
        }
    }

    private var installationDetails: some View {
        GroupBox("현재 구성") {
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
                DetailRow(label: "서비스", value: store.status?.service?.summary ?? "확인할 수 없음")
                DetailRow(label: "Codex shim", value: store.status?.codexShim?.summary ?? "확인할 수 없음")
                DetailRow(label: "호스트", value: store.settings?.hostname ?? "—")
                DetailRow(label: "Codex 자동 시작", value: store.settings?.codexAutoStart == true ? "켜짐" : "꺼짐")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
        }
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct DetailRow: View {
    let label: String
    let value: String
    var body: some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }
}

struct NotInstalledView: View {
    let store: AppStore

    var body: some View {
        ContentUnavailableView {
            Label("OCX가 설치되지 않았습니다", systemImage: "terminal")
        } description: {
            Text("OCX Bar는 별도로 설치된 ocx를 관리하는 동반 앱입니다.")
        } actions: {
            VStack(spacing: 12) {
                Text("npm install -g @bitkyc08/opencodex")
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                    .padding(10)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                HStack {
                    Button("설치 명령 복사") { store.copyInstallCommand() }
                    Button("다시 찾기") { Task { await store.rediscover() } }
                }
            }
        }
    }
}
