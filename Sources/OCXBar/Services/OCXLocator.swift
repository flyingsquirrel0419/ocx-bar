import Foundation

struct OCXLocator: Sendable {
    static let minimumVersion = SemanticVersion("2.7.8")!
    let runner: any ProcessRunning

    func locate(customPath: String?) async -> OCXInstallation? {
        var candidates: [URL] = []
        if let customPath, !customPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            candidates.append(URL(fileURLWithPath: (customPath as NSString).expandingTildeInPath))
        }

        if let shellPath = await loginShellPath() {
            candidates.append(URL(fileURLWithPath: shellPath))
        }
        candidates.append(URL(fileURLWithPath: "/opt/homebrew/bin/ocx"))
        candidates.append(URL(fileURLWithPath: "/usr/local/bin/ocx"))

        var seen = Set<String>()
        for candidate in candidates where seen.insert(candidate.standardizedFileURL.path).inserted {
            if let installation = await validate(candidate) { return installation }
        }
        return nil
    }

    func validate(_ url: URL) async -> OCXInstallation? {
        guard FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
        guard let result = try? await runner.run(executable: url, arguments: ["--version"], timeout: 5),
              result.exitCode == 0,
              result.combinedOutput.localizedCaseInsensitiveContains("opencodex"),
              let version = SemanticVersion(result.combinedOutput) else { return nil }
        return OCXInstallation(executableURL: url.resolvingSymlinksInPath(), version: version, rawVersion: result.combinedOutput.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func loginShellPath() async -> String? {
        let shell = URL(fileURLWithPath: "/bin/zsh")
        guard let result = try? await runner.run(
            executable: shell,
            arguments: ["-lic", "command -v ocx"],
            timeout: 5
        ), result.exitCode == 0 else { return nil }
        let value = result.stdout
            .split(whereSeparator: { $0.isNewline })
            .last
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.hasPrefix("/") == true ? value : nil
    }
}
