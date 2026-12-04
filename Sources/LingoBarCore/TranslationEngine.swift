import Foundation

public enum TranslationBackend: String, CaseIterable, Codable, Sendable {
    case quick
    case localOrCustomLLM
}

public struct TranslationResult: Equatable, Sendable {
    public let translatedText: String
    public let detectedSourceISO: String
    public let targetISO: String

    public init(translatedText: String, detectedSourceISO: String, targetISO: String) {
        self.translatedText = translatedText
        self.detectedSourceISO = detectedSourceISO
        self.targetISO = targetISO
    }
}

public enum TranslationError: Error, LocalizedError {
    case emptyInput
    case invalidEndpoint
    case networkFailure(String)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .emptyInput: return "Empty input."
        case .invalidEndpoint: return "Invalid endpoint URL."
        case .networkFailure(let msg): return msg
        case .invalidResponse: return "Could not parse translation response."
        }
    }
}

public enum TranslationEngine {
    /// Parses Google Translate GTX JSON payload: `[[["translated","orig",...], ...], null, "en"]`
    public static func parseGTXResponse(_ data: Data) throws -> (text: String, detectedSource: String?) {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [Any],
              let segments = root.first as? [Any] else {
            throw TranslationError.invalidResponse
        }

        var parts: [String] = []
        for seg in segments {
            if let arr = seg as? [Any], let chunk = arr.first as? String {
                parts.append(chunk)
            }
        }
        let joined = parts.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !joined.isEmpty else {
            throw TranslationError.invalidResponse
        }
        let detected = root.count > 2 ? (root[2] as? String) : nil
        return (joined, detected)
    }

    public static func translate(
        text: String,
        targetPreference: TargetLanguage,
        style: RewriteStyle,
        settings: LingoBarSettings
    ) async throws -> TranslationResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TranslationError.emptyInput }

        let (srcISO, dstISO) = LanguageDetector.resolveTarget(preference: targetPreference, sourceText: trimmed)

        switch settings.backend {
        case .quick:
            return try await translateViaGTX(text: trimmed, sourceISO: srcISO, targetISO: dstISO)
        case .localOrCustomLLM:
            return try await translateViaOpenAICompatible(
                text: trimmed,
                sourceISO: srcISO,
                targetISO: dstISO,
                style: style,
                endpoint: settings.llmEndpoint,
                model: settings.llmModel,
                apiKey: settings.llmAPIKey
            )
        }
    }

    private static func translateViaGTX(text: String, sourceISO: String, targetISO: String) async throws -> TranslationResult {
        var comps = URLComponents(string: "https://translate.googleapis.com/translate_a/single")!
        comps.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: "auto"),
            URLQueryItem(name: "tl", value: targetISO),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text)
        ]
        guard let url = comps.url else { throw TranslationError.invalidEndpoint }

        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw TranslationError.networkFailure("HTTP \(http.statusCode)")
        }

        let parsed = try parseGTXResponse(data)
        return TranslationResult(
            translatedText: parsed.text,
            detectedSourceISO: parsed.detectedSource ?? sourceISO,
            targetISO: targetISO
        )
    }

    private static func translateViaOpenAICompatible(
        text: String,
        sourceISO: String,
        targetISO: String,
        style: RewriteStyle,
        endpoint: String,
        model: String,
        apiKey: String
    ) async throws -> TranslationResult {
        guard let url = URL(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw TranslationError.invalidEndpoint
        }

        let instruction: String
        switch style {
        case .translate:
            instruction = "Translate the user text into language ISO '\(targetISO)'. Return ONLY the translated text without quotes or explanations."
        case .professional:
            instruction = "Translate and polish the user text into natural, professional language ISO '\(targetISO)'. Return ONLY the final text."
        case .concise:
            instruction = "Translate and rewrite the user text into crisp, concise language ISO '\(targetISO)'. Return ONLY the final text."
        }

        let payload: [String: Any] = [
            "model": model.isEmpty ? "default" : model,
            "temperature": 0.2,
            "messages": [
                ["role": "system", "content": instruction],
                ["role": "user", "content": text]
            ]
        ]

        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            req.setValue("Bearer \(apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw TranslationError.networkFailure("LLM HTTP \(http.statusCode)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw TranslationError.invalidResponse
        }

        return TranslationResult(
            translatedText: content.trimmingCharacters(in: .whitespacesAndNewlines),
            detectedSourceISO: sourceISO,
            targetISO: targetISO
        )
    }

    /// Derives the OpenAI-compatible `/models` URL from any base or `/chat/completions` endpoint.
    public static func modelsEndpoint(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized: String
        if trimmed.hasSuffix("/chat/completions") {
            normalized = String(trimmed.dropLast("/chat/completions".count)) + "/models"
        } else if trimmed.hasSuffix("/") {
            normalized = trimmed + "models"
        } else if trimmed.hasSuffix("/v1") {
            normalized = trimmed + "/models"
        } else {
            normalized = trimmed + "/v1/models"
        }
        guard let url = URL(string: normalized),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }
        return url
    }

    public static func ollamaTagsEndpoint(from raw: String) -> URL? {
        guard let url = modelsEndpoint(from: raw),
              var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        comps.path = "/api/tags"
        comps.query = nil
        return comps.url
    }

    public static func parseModelsResponse(_ data: Data) -> [String] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        var found: [String] = []
        if let arr = json["data"] as? [[String: Any]] {
            for item in arr {
                if let id = item["id"] as? String, !id.isEmpty {
                    found.append(id)
                }
            }
        }
        if found.isEmpty, let arr = json["models"] as? [[String: Any]] {
            for item in arr {
                if let name = item["name"] as? String, !name.isEmpty {
                    found.append(name)
                }
            }
        }
        return Array(Set(found)).sorted()
    }

    public static func fetchModels(endpoint: String, apiKey: String, timeout: TimeInterval = 5) async throws -> [String] {
        guard let modelsURL = modelsEndpoint(from: endpoint) else {
            throw TranslationError.invalidEndpoint
        }
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        func query(_ url: URL) async -> [String] {
            var req = URLRequest(url: url, timeoutInterval: timeout)
            req.httpMethod = "GET"
            if !key.isEmpty {
                req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            }
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                return []
            }
            return parseModelsResponse(data)
        }

        let primary = await query(modelsURL)
        if !primary.isEmpty { return primary }
        if let tagsURL = ollamaTagsEndpoint(from: endpoint) {
            let ollama = await query(tagsURL)
            if !ollama.isEmpty { return ollama }
        }
        return []
    }

    public static func discoverLocalServer() async -> (endpoint: String, models: [String])? {
        let candidates = [
            "http://127.0.0.1:11434/v1/chat/completions",
            "http://127.0.0.1:1234/v1/chat/completions",
            "http://127.0.0.1:8080/v1/chat/completions",
            "http://127.0.0.1:8000/v1/chat/completions"
        ]
        for candidate in candidates {
            if let models = try? await fetchModels(endpoint: candidate, apiKey: "", timeout: 1.2),
               !models.isEmpty {
                return (candidate, models)
            }
        }
        return nil
    }
}
