import Foundation

enum AppSection: String, CaseIterable, Identifiable {
    case overview
    case providers
    case models
    case activity
    case maintenance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "개요"
        case .providers: "공급자"
        case .models: "모델"
        case .activity: "활동"
        case .maintenance: "유지관리"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: "gauge.with.dots.needle.33percent"
        case .providers: "network"
        case .models: "cpu"
        case .activity: "waveform.path.ecg"
        case .maintenance: "wrench.and.screwdriver"
        }
    }
}

enum RuntimeState: Equatable {
    case locating
    case notInstalled
    case incompatible(String)
    case stopped
    case running
    case transitioning(String)
    case failed(String)

    var title: String {
        switch self {
        case .locating: "OCX 찾는 중"
        case .notInstalled: "OCX 미설치"
        case .incompatible: "호환되지 않음"
        case .stopped: "중지됨"
        case .running: "실행 중"
        case .transitioning(let action): action
        case .failed: "오류"
        }
    }

    var symbol: String {
        switch self {
        case .running: "bolt.circle.fill"
        case .transitioning, .locating: "arrow.triangle.2.circlepath.circle"
        case .stopped: "bolt.slash.circle"
        case .notInstalled, .incompatible, .failed: "exclamationmark.triangle"
        }
    }

    var isRunning: Bool { self == .running }
}

struct SemanticVersion: Comparable, CustomStringConvertible, Sendable {
    let major: Int
    let minor: Int
    let patch: Int

    init?(_ text: String) {
        for candidate in text.split(whereSeparator: { !$0.isNumber && $0 != "." }) {
            let parts = candidate.split(separator: ".")
            guard parts.count >= 3,
                  let major = Int(parts[0]),
                  let minor = Int(parts[1]),
                  let patch = Int(parts[2]) else { continue }
            self.major = major
            self.minor = minor
            self.patch = patch
            return
        }
        return nil
    }

    var description: String { "\(major).\(minor).\(patch)" }

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }
}

struct OCXInstallation: Equatable, Sendable {
    let executableURL: URL
    let version: SemanticVersion
    let rawVersion: String
}

struct CommandResult: Sendable {
    let exitCode: Int32
    let stdout: String
    let stderr: String

    var combinedOutput: String {
        [stdout, stderr].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.joined(separator: "\n")
    }
}

enum OCXError: LocalizedError {
    case executableNotFound
    case invalidExecutable(String)
    case commandFailed(String)
    case timedOut
    case invalidResponse
    case serviceUnavailable
    case api(Int, String)

    var errorDescription: String? {
        switch self {
        case .executableNotFound: "설치된 ocx를 찾을 수 없습니다."
        case .invalidExecutable(let value): "올바른 ocx 실행 파일이 아닙니다: \(value)"
        case .commandFailed(let output): output.isEmpty ? "ocx 명령이 실패했습니다." : output
        case .timedOut: "ocx 명령 시간이 초과되었습니다."
        case .invalidResponse: "ocx가 예상하지 못한 응답을 반환했습니다."
        case .serviceUnavailable: "ocx 프록시가 실행 중이 아닙니다."
        case .api(let status, let message): "관리 API 오류(\(status)): \(message)"
        }
    }
}
