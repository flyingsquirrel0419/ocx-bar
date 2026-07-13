import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class AppStore {
    var runtimeState: RuntimeState = .locating
    var installation: OCXInstallation?
    var status: OCXStatus?
    var health: HealthResponse?
    var settings: OCXSettings?
    var usage: UsageResponse?
    var providers: [ProviderInfo] = []
    var models: [ModelInfo] = []
    var logs: [RequestLogEntry] = []
    var debugSettings: DebugSettings?
    var selectedModels: SelectedModelsResponse?
    var subagentModels: SubagentModelsResponse?
    var effortCaps: EffortCapsResponse?
    var quotas: ProviderQuotaResponse?
    var selectedSection: AppSection = .overview
    var commandOutput = ""
    var notice: String?
    var customExecutablePath: String
    var launchAtLogin: Bool

    private let runner: any ProcessRunning
    private let locator: OCXLocator
    private let cli: OCXCLIClient
    private var monitorTask: Task<Void, Never>?
    private var commandInProgress = false

    init(runner: any ProcessRunning = SystemProcessRunner()) {
        self.runner = runner
        self.locator = OCXLocator(runner: runner)
        self.cli = OCXCLIClient(runner: runner)
        self.customExecutablePath = UserDefaults.standard.string(forKey: "customOCXPath") ?? ""
        self.launchAtLogin = LoginItemManager.isEnabled
    }

    var isBusy: Bool {
        if case .transitioning = runtimeState { return true }
        return false
    }

    var versionText: String { installation.map { "v\($0.version)" } ?? "—" }
    var defaultProviderText: String { status?.defaultProvider ?? "—" }

    func startMonitoring() {
        guard monitorTask == nil else { return }
        monitorTask = Task { [weak self] in
            guard let self else { return }
            await self.rediscover()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { break }
                await self.refresh()
            }
        }
    }

    func stopMonitoring() {
        monitorTask?.cancel()
        monitorTask = nil
    }

    func rediscover() async {
        guard !commandInProgress else { return }
        runtimeState = .locating
        let found = await locator.locate(customPath: customExecutablePath)
        installation = found
        guard let found else {
            status = nil
            runtimeState = .notInstalled
            return
        }
        if found.version < OCXLocator.minimumVersion {
            runtimeState = .incompatible("최소 지원 버전은 \(OCXLocator.minimumVersion)입니다.")
        }
        await refresh()
    }

    func saveCustomExecutablePath(_ path: String) async {
        customExecutablePath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(customExecutablePath, forKey: "customOCXPath")
        await rediscover()
    }

    func refresh() async {
        guard !commandInProgress, let installation else { return }
        do {
            let newStatus = try await cli.status(using: installation)
            status = newStatus
            if installation.version < OCXLocator.minimumVersion {
                runtimeState = .incompatible("설치됨: \(installation.version), 필요: \(OCXLocator.minimumVersion)+")
                return
            }
            guard newStatus.proxy.running else {
                clearLiveData()
                runtimeState = .stopped
                return
            }
            runtimeState = .running
            guard let baseURL = newStatus.baseURL else { throw OCXError.invalidResponse }
            await refreshManagementData(client: ManagementAPIClient(baseURL: baseURL))
        } catch {
            runtimeState = .failed(error.localizedDescription)
        }
    }

    func runCommand(_ arguments: [String], label: String, timeout: TimeInterval = 90) async {
        guard !commandInProgress, let installation else { return }
        commandInProgress = true
        runtimeState = .transitioning(label)
        notice = nil
        do {
            let result = try await cli.command(arguments, using: installation, timeout: timeout)
            commandOutput = result.combinedOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            notice = "\(label) 완료"
        } catch {
            commandOutput = error.localizedDescription
            notice = error.localizedDescription
        }
        commandInProgress = false
        await refreshAfterDelay()
    }

    func startProxy() async {
        guard let status else { return }
        if status.serviceInstalled {
            await runCommand(["service", "start"], label: "프록시 시작")
        } else {
            await runCommand(["service", "install"], label: "서비스 설치 및 시작", timeout: 120)
        }
    }

    func updateOCX() async {
        let wasRunning = status?.proxy.running == true
        await runCommand(["update"], label: "OCX 업데이트", timeout: 300)
        installation = await locator.locate(customPath: customExecutablePath)
        await refresh()
        if wasRunning, status?.proxy.running != true {
            await runCommand(["service", "start"], label: "프록시 다시 시작")
        }
    }

    func setProviderDefault(_ name: String) async {
        await runCommand(["provider", "set-default", name], label: "기본 공급자 변경")
    }

    func addProvider(_ draft: ProviderDraft) async {
        await withAPI(label: "공급자 저장") { client in try await client.addProvider(draft) }
    }

    func setProviderDisabled(_ provider: ProviderInfo, disabled: Bool) async {
        await withAPI(label: disabled ? "공급자 비활성화" : "공급자 활성화") { client in
            try await client.setProviderDisabled(provider.name, disabled: disabled)
        }
    }

    func deleteProvider(_ provider: ProviderInfo) async {
        await withAPI(label: "공급자 삭제") { client in try await client.deleteProvider(provider.name) }
    }

    func setModelEnabled(_ model: ModelInfo, enabled: Bool) async {
        var disabled = Set(models.filter(\.disabled).map(\.namespaced))
        if enabled { disabled.remove(model.namespaced) } else { disabled.insert(model.namespaced) }
        await withAPI(label: enabled ? "모델 활성화" : "모델 비활성화") { client in
            try await client.setDisabledModels(Array(disabled).sorted())
        }
    }

    func setSubagentModel(_ name: String, enabled: Bool) async {
        var chosen = subagentModels?.chosen ?? []
        if enabled, !chosen.contains(name), chosen.count < 5 { chosen.append(name) }
        if !enabled { chosen.removeAll { $0 == name } }
        await withAPI(label: "서브에이전트 모델 저장") { client in try await client.setSubagentModels(chosen) }
    }

    func setDebugFlag(_ keyPath: KeyPath<DebugSettings, Bool>, enabled: Bool) async {
        await withAPI(label: "디버그 설정 변경") { client in
            if keyPath == \DebugSettings.enabled { try await client.setDebug(debug: enabled) }
            else if keyPath == \DebugSettings.usage { try await client.setDebug(usage: enabled) }
            else { try await client.setDebug(injection: enabled) }
        }
    }

    func setCodexAutoStart(_ enabled: Bool) async {
        await withAPI(label: "Codex 자동 시작 설정") { client in try await client.setCodexAutoStart(enabled) }
    }

    func oauthLogin(provider: String) async {
        await withAPI(label: "OAuth 로그인 시작") { client in try await client.oauthLogin(provider: provider) }
    }

    func oauthLogout(provider: String) async {
        await withAPI(label: "OAuth 로그아웃") { client in try await client.oauthLogout(provider: provider) }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LoginItemManager.setEnabled(enabled)
            launchAtLogin = LoginItemManager.isEnabled
            notice = enabled ? "로그인 시 OCX Bar를 실행합니다." : "로그인 자동 실행을 껐습니다."
        } catch {
            launchAtLogin = LoginItemManager.isEnabled
            notice = "로그인 항목 변경 실패: \(error.localizedDescription)"
        }
    }

    func copyInstallCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("npm install -g @bitkyc08/opencodex", forType: .string)
        notice = "설치 명령을 복사했습니다."
    }

    private func refreshManagementData(client: ManagementAPIClient) async {
        if let value = try? await client.health() { health = value }
        if let value = try? await client.settings() { settings = value }
        if let value = try? await client.usage() { usage = value }
        if let value = try? await client.providers() { providers = value }
        if let value = try? await client.models() { models = value }
        if let value = try? await client.logs() { logs = value }
        if let value = try? await client.debugSettings() { debugSettings = value }
        if let value = try? await client.selectedModels() { selectedModels = value }
        if let value = try? await client.subagentModels() { subagentModels = value }
        if let value = try? await client.effortCaps() { effortCaps = value }
        if let value = try? await client.providerQuotas() { quotas = value }
    }

    private func withAPI(label: String, action: @escaping (ManagementAPIClient) async throws -> Void) async {
        guard !commandInProgress, let baseURL = status?.baseURL else {
            notice = OCXError.serviceUnavailable.localizedDescription
            return
        }
        commandInProgress = true
        runtimeState = .transitioning(label)
        do {
            try await action(ManagementAPIClient(baseURL: baseURL))
            notice = "\(label) 완료"
        } catch {
            notice = error.localizedDescription
        }
        commandInProgress = false
        await refreshAfterDelay()
    }

    private func refreshAfterDelay() async {
        try? await Task.sleep(for: .milliseconds(350))
        await refresh()
    }

    private func clearLiveData() {
        health = nil
        usage = nil
        providers = []
        models = []
        logs = []
        debugSettings = nil
        selectedModels = nil
        subagentModels = nil
        effortCaps = nil
        quotas = nil
    }
}
