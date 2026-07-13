import Foundation

struct ManagementAPIClient: Sendable {
    let baseURL: URL
    var session: URLSession = .shared

    func health() async throws -> HealthResponse { try await get("healthz") }
    func settings() async throws -> OCXSettings { try await get("api/settings") }
    func usage(range: String = "30d") async throws -> UsageResponse { try await get("api/usage?range=\(range)") }
    func providers() async throws -> [ProviderInfo] { try await get("api/providers") }
    func models() async throws -> [ModelInfo] { try await get("api/models") }
    func logs(limit: Int = 100) async throws -> [RequestLogEntry] { try await get("api/logs?limit=\(limit)") }
    func debugSettings() async throws -> DebugSettings { try await get("api/debug") }
    func selectedModels() async throws -> SelectedModelsResponse { try await get("api/selected-models") }
    func subagentModels() async throws -> SubagentModelsResponse { try await get("api/subagent-models") }
    func effortCaps() async throws -> EffortCapsResponse { try await get("api/effort-caps") }
    func providerQuotas() async throws -> ProviderQuotaResponse { try await get("api/provider-quotas") }

    func setCodexAutoStart(_ enabled: Bool) async throws {
        let _: APIAcknowledgement = try await send("api/settings", method: "PUT", body: ["codexAutoStart": enabled])
    }

    func addProvider(_ draft: ProviderDraft) async throws {
        struct ProviderBody: Encodable {
            let name: String
            let provider: Configuration
            let setDefault: Bool
            struct Configuration: Encodable {
                let adapter: String
                let baseUrl: String
                let apiKey: String?
                let defaultModel: String?
            }
        }
        let body = ProviderBody(
            name: draft.name,
            provider: .init(
                adapter: draft.adapter,
                baseUrl: draft.baseURL,
                apiKey: draft.apiKey.isEmpty ? nil : draft.apiKey,
                defaultModel: draft.defaultModel.isEmpty ? nil : draft.defaultModel
            ),
            setDefault: draft.setDefault
        )
        let _: APIAcknowledgement = try await send("api/providers", method: "POST", body: body)
    }

    func setProviderDisabled(_ name: String, disabled: Bool) async throws {
        let escaped = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let _: APIAcknowledgement = try await send("api/providers?name=\(escaped)", method: "PATCH", body: ["disabled": disabled])
    }

    func deleteProvider(_ name: String) async throws {
        let escaped = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let _: APIAcknowledgement = try await send("api/providers?name=\(escaped)", method: "DELETE", body: Optional<String>.none)
    }

    func setDisabledModels(_ models: [String]) async throws {
        let _: APIAcknowledgement = try await send("api/disabled-models", method: "PUT", body: ["models": models])
    }

    func setSubagentModels(_ models: [String]) async throws {
        let _: APIAcknowledgement = try await send("api/subagent-models", method: "PUT", body: ["models": Array(models.prefix(5))])
    }

    func setSelectedModels(provider: String, models: [String]) async throws {
        struct Body: Encodable { let provider: String; let models: [String] }
        let _: APIAcknowledgement = try await send("api/selected-models", method: "PUT", body: Body(provider: provider, models: models))
    }

    func setDebug(debug: Bool? = nil, usage: Bool? = nil, injection: Bool? = nil) async throws {
        struct Body: Encodable { let debug: Bool?; let usage: Bool?; let injection: Bool? }
        let _: DebugSettings = try await send("api/debug", method: "PUT", body: Body(debug: debug, usage: usage, injection: injection))
    }

    func oauthLogin(provider: String) async throws {
        struct Body: Encodable { let provider: String; let addAccount: Bool }
        let _: APIAcknowledgement = try await send("api/oauth/login", method: "POST", body: Body(provider: provider, addAccount: false))
    }

    func oauthLogout(provider: String) async throws {
        let escaped = provider.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? provider
        let _: APIAcknowledgement = try await send("api/oauth/logout?provider=\(escaped)", method: "POST", body: Optional<String>.none)
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try await request(path, method: "GET", body: nil)
    }

    private func send<T: Decodable, Body: Encodable>(_ path: String, method: String, body: Body?) async throws -> T {
        let data = try body.map { try JSONEncoder().encode($0) }
        return try await request(path, method: method, body: data)
    }

    private func request<T: Decodable>(_ path: String, method: String, body: Data?) async throws -> T {
        guard let url = URL(string: path, relativeTo: baseURL) else { throw OCXError.invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 15
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw OCXError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(APIErrorBody.self, from: data).error) ?? String(decoding: data, as: UTF8.self)
            throw OCXError.api(http.statusCode, message)
        }
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw OCXError.invalidResponse }
    }
}

private struct APIErrorBody: Decodable { let error: String }
