import Foundation

struct OCXStatus: Decodable, Sendable {
    struct Proxy: Decodable, Sendable {
        struct Health: Decodable, Sendable {
            let ok: Bool
            let url: String
            let message: String?
        }
        let running: Bool
        let pid: Int?
        let health: Health?
    }

    struct Dashboard: Decodable, Sendable { let url: String? }
    struct Listen: Decodable, Sendable {
        let port: Int?
        let hostname: String?
        let source: String?
    }
    struct Summary: Decodable, Sendable { let summary: String? }
    struct ConfigState: Decodable, Sendable {
        let source: String?
        let error: String?
    }

    let schemaVersion: Int?
    let proxy: Proxy
    let dashboard: Dashboard?
    let listen: Listen?
    let codexAutostart: Bool?
    let defaultProvider: String?
    let config: ConfigState?
    let service: Summary?
    let codexShim: Summary?

    var baseURL: URL? {
        guard let value = proxy.health?.url, var components = URLComponents(string: value) else { return nil }
        components.path = "/"
        components.query = nil
        components.fragment = nil
        return components.url
    }

    var serviceInstalled: Bool {
        service?.summary?.localizedCaseInsensitiveContains("installed") == true
    }
}

struct HealthResponse: Decodable, Sendable {
    let status: String
    let service: String?
    let version: String?
    let uptime: Double?
    let pid: Int?
    let port: Int?
}

struct OCXSettings: Codable, Sendable {
    let codexAutoStart: Bool
    let port: Int
    let hostname: String
}

struct UsageResponse: Decodable, Sendable {
    struct Summary: Decodable, Sendable {
        let requests: Int
        let inputTokens: Int
        let outputTokens: Int
        let totalTokens: Int
        let coverageRatio: Double?
    }
    struct Day: Decodable, Identifiable, Sendable {
        let date: String
        let requests: Int
        let totalTokens: Int
        var id: String { date }
    }
    struct ModelUsage: Decodable, Identifiable, Sendable {
        let provider: String
        let model: String
        let requests: Int
        let totalTokens: Int
        var id: String { "\(provider)/\(model)" }
    }
    let range: String
    let summary: Summary
    let days: [Day]
    let models: [ModelUsage]
}

struct ProviderInfo: Codable, Identifiable, Sendable {
    let name: String
    let adapter: String
    let baseUrl: String
    let defaultModel: String?
    let hasApiKey: Bool
    let disabled: Bool
    var id: String { name }
}

struct ModelInfo: Decodable, Identifiable, Sendable {
    let provider: String
    let id: String
    let namespaced: String
    let disabled: Bool
    let native: Bool?
    let contextWindow: Int?
    let inputModalities: [String]?
    let reasoningEfforts: [String]?
}

struct RequestLogEntry: Decodable, Identifiable, Sendable {
    struct Usage: Decodable, Sendable {
        let inputTokens: Int?
        let outputTokens: Int?
        let totalTokens: Int?
    }
    let requestId: String
    let timestamp: Double
    let model: String
    let provider: String
    let status: Int?
    let durationMs: Double?
    let terminalStatus: String?
    let usage: Usage?
    var id: String { requestId }
}

struct DebugSettings: Decodable, Sendable {
    let enabled: Bool
    let usage: Bool
    let injection: Bool
}

struct SelectedModelsResponse: Decodable, Sendable {
    let selected: [String: [String]]
    let available: [String: [String]]
}

struct SubagentModelsResponse: Decodable, Sendable {
    let chosen: [String]
    let available: [String]
}

struct EffortCapsResponse: Decodable, Sendable {
    let effortCap: String?
    let subagentEffortCap: String?
    let efforts: [String]
}

struct ProviderQuotaResponse: Decodable, Sendable {
    struct Report: Decodable, Identifiable, Sendable {
        struct Quota: Decodable, Sendable {
            let fiveHourPercent: Double?
            let resetCredits: Double?
        }
        let provider: String
        let label: String?
        let quota: Quota?
        var id: String { provider }
    }
    let reports: [Report]
}

struct ProviderDraft: Sendable {
    var name = ""
    var adapter = "openai-chat"
    var baseURL = ""
    var defaultModel = ""
    var apiKey = ""
    var setDefault = false
}

struct APIAcknowledgement: Decodable, Sendable {
    let ok: Bool?
    let success: Bool?
    let error: String?
}
