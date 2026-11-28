import Foundation

public struct ChatMessage: Codable, Hashable {
    public let role: String
    public let content: String
    public init(role: String, content: String) { self.role = role; self.content = content }
}

struct OpenAIRequest: Encodable {
    let model: String
    let messages: [ChatMessage]
    let temperature: Double = 0.2
    let maxTokens: Int = 4096
    enum CodingKeys: String, CodingKey { case model, messages, temperature, maxTokens = "max_tokens" }
}

struct OpenAIResponse: Decodable {
    struct Choice: Decodable { struct Msg: Decodable { let content: String? }; let message: Msg }
    let choices: [Choice]
}

struct AnthropicRequest: Encodable {
    let model: String
    let max_tokens: Int = 4096
    let messages: [ChatMessage]
}

struct AnthropicResponse: Decodable {
    struct Block: Decodable { let type: String; let text: String? }
    let content: [Block]
}

/// OpenAI 兼容 + Anthropic 两种格式的客户端。Key 只在请求头里用，不写日志、不上报。
public final class APIClient {
    public let provider: ProviderPreset
    public let apiKey: String
    public let model: String
    public init(provider: ProviderPreset, apiKey: String, model: String) {
        self.provider = provider; self.apiKey = apiKey; self.model = model
    }

    public func chat(messages: [ChatMessage]) async throws -> String {
        switch provider.format {
        case .anthropic: return try await anthropicChat(messages: messages)
        case .openAICompatible: return try await openAIChat(messages: messages)
        }
    }

    private func openAIChat(messages: [ChatMessage]) async throws -> String {
        guard let url = URL(string: provider.baseURL + "/chat/completions") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 120
        req.httpBody = try JSONEncoder().encode(OpenAIRequest(model: model, messages: messages))
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "DSHiOS", code: 1, userInfo: [NSLocalizedDescriptionKey: "模型请求失败，状态码 \((response as? HTTPURLResponse)?.statusCode ?? -1)，请检查 Key、Base URL 和模型名"])
        }
        let decoded = try JSONDecoder().decode(OpenAIResponse.self, from: data)
        return decoded.choices.first?.message.content ?? ""
    }

    private func anthropicChat(messages: [ChatMessage]) async throws -> String {
        guard let url = URL(string: provider.baseURL + "/messages") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 120
        req.httpBody = try JSONEncoder().encode(AnthropicRequest(model: model, messages: messages))
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "DSHiOS", code: 1, userInfo: [NSLocalizedDescriptionKey: "Claude 请求失败，状态码 \((response as? HTTPURLResponse)?.statusCode ?? -1)，请检查 Key 和模型名"])
        }
        let decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        return decoded.content.first(where: { $0.type == "text" })?.text ?? ""
    }
}
