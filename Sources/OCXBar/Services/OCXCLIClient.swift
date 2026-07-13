import Foundation

struct OCXCLIClient: Sendable {
    let runner: any ProcessRunning

    func status(using installation: OCXInstallation) async throws -> OCXStatus {
        let result = try await runner.run(executable: installation.executableURL, arguments: ["status", "--json"], timeout: 15)
        guard result.exitCode == 0 else { throw OCXError.commandFailed(result.combinedOutput) }
        guard let data = result.stdout.data(using: .utf8),
              let status = try? JSONDecoder().decode(OCXStatus.self, from: data) else {
            throw OCXError.invalidResponse
        }
        return status
    }

    func command(_ arguments: [String], using installation: OCXInstallation, timeout: TimeInterval = 90) async throws -> CommandResult {
        let result = try await runner.run(executable: installation.executableURL, arguments: arguments, timeout: timeout)
        guard result.exitCode == 0 else { throw OCXError.commandFailed(result.combinedOutput) }
        return result
    }
}
