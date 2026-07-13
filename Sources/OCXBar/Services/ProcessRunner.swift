import Foundation

protocol ProcessRunning: Sendable {
    func run(executable: URL, arguments: [String], timeout: TimeInterval) async throws -> CommandResult
}

final class SystemProcessRunner: ProcessRunning, @unchecked Sendable {
    func run(executable: URL, arguments: [String], timeout: TimeInterval = 30) async throws -> CommandResult {
        try await Task.detached(priority: .userInitiated) {
            try Self.runSynchronously(executable: executable, arguments: arguments, timeout: timeout)
        }.value
    }

    private static func runSynchronously(executable: URL, arguments: [String], timeout: TimeInterval) throws -> CommandResult {
        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        var environment = ProcessInfo.processInfo.environment
        let inheritedPath = environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        let pathEntries = [
            executable.deletingLastPathComponent().path,
            "/opt/homebrew/bin",
            "/usr/local/bin",
            inheritedPath,
        ]
        environment["PATH"] = pathEntries.joined(separator: ":")
        process.environment = environment

        try process.run()

        let outputGroup = DispatchGroup()
        let lock = NSLock()
        var stdoutData = Data()
        var stderrData = Data()

        outputGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            lock.lock(); stdoutData = data; lock.unlock()
            outputGroup.leave()
        }
        outputGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            lock.lock(); stderrData = data; lock.unlock()
            outputGroup.leave()
        }

        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        if process.isRunning {
            process.terminate()
            _ = outputGroup.wait(timeout: .now() + 2)
            throw OCXError.timedOut
        }
        outputGroup.wait()

        return CommandResult(
            exitCode: process.terminationStatus,
            stdout: String(decoding: stdoutData, as: UTF8.self),
            stderr: String(decoding: stderrData, as: UTF8.self)
        )
    }
}
