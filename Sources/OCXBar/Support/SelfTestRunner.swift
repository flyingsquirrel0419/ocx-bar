import Foundation

enum SelfTestRunner {
    static func run() async -> Int32 {
        var failures: [String] = []

        check(SemanticVersion("opencodex 2.7.8") == SemanticVersion("2.7.8"), "CLI 버전 파싱", failures: &failures)
        check(SemanticVersion("2.7.7")! < SemanticVersion("2.7.8")!, "버전 비교", failures: &failures)
        check(SemanticVersion("unknown") == nil, "잘못된 버전 거부", failures: &failures)

        do {
            let status = try decodeStatusFixture()
            check(status.proxy.running, "상태 JSON 실행 여부", failures: &failures)
            check(status.serviceInstalled, "서비스 설치 감지", failures: &failures)
            check(status.baseURL?.absoluteString == "http://127.0.0.1:10100/", "관리 API 기준 URL", failures: &failures)
        } catch {
            failures.append("상태 JSON 디코딩: \(error)")
        }

        do {
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            let executable = directory.appendingPathComponent("ocx")
            _ = FileManager.default.createFile(atPath: executable.path, contents: Data())
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
            let fake = SelfTestProcessRunner(results: [
                executable.path: CommandResult(exitCode: 0, stdout: "opencodex 2.7.8\n", stderr: "")
            ])
            let located = await OCXLocator(runner: fake).locate(customPath: executable.path)
            check(located?.executableURL.path == executable.path, "사용자 지정 경로 우선 탐색", failures: &failures)
            let missing = await OCXLocator(runner: SelfTestProcessRunner(results: [:])).locate(customPath: "/missing/ocx")
            check(missing == nil, "잘못된 실행 파일 거부", failures: &failures)
        } catch {
            failures.append("실행 파일 탐색 검사: \(error)")
        }

        if ProcessInfo.processInfo.environment["OCX_INTEGRATION_TEST"] == "1" {
            let runner = SystemProcessRunner()
            let locator = OCXLocator(runner: runner)
            if let installation = await locator.locate(customPath: nil) {
                do {
                    let status = try await OCXCLIClient(runner: runner).status(using: installation)
                    check(status.schemaVersion != nil, "실제 ocx status --json", failures: &failures)
                    if status.proxy.running, let baseURL = status.baseURL {
                        let health = try await ManagementAPIClient(baseURL: baseURL).health()
                        check(health.status == "ok", "실제 /healthz", failures: &failures)
                    }
                } catch {
                    failures.append("실제 OCX 통합 검사: \(error)")
                }
            } else {
                failures.append("실제 OCX 통합 검사: ocx를 찾지 못함")
            }
        } else {
            print("SKIP 실제 OCX 통합 검사 (OCX_INTEGRATION_TEST=1로 활성화)")
        }

        if failures.isEmpty {
            print("PASS OCX Bar self-test")
            return 0
        }
        for failure in failures { print("FAIL \(failure)") }
        return 1
    }

    private static func check(_ condition: @autoclosure () -> Bool, _ name: String, failures: inout [String]) {
        if condition() { print("PASS \(name)") }
        else { failures.append(name) }
    }

    private static func decodeStatusFixture() throws -> OCXStatus {
        let json = #"""
        {
          "schemaVersion": 1,
          "proxy": {"running": true, "pid": 42, "health": {"ok": true, "url": "http://127.0.0.1:10100/healthz", "message": "ok"}},
          "dashboard": {"url": "http://localhost:10100/"},
          "listen": {"port": 10100, "hostname": null, "source": "runtime"},
          "codexAutostart": true,
          "defaultProvider": "example",
          "config": {"source": "file", "error": null},
          "service": {"summary": "installed (launchd)"},
          "codexShim": {"summary": "present"}
        }
        """#
        return try JSONDecoder().decode(OCXStatus.self, from: Data(json.utf8))
    }
}

private struct SelfTestProcessRunner: ProcessRunning {
    let results: [String: CommandResult]

    func run(executable: URL, arguments: [String], timeout: TimeInterval) async throws -> CommandResult {
        if executable.path == "/bin/zsh" {
            return CommandResult(exitCode: 1, stdout: "", stderr: "not found")
        }
        return results[executable.path] ?? CommandResult(exitCode: 1, stdout: "", stderr: "invalid")
    }
}
