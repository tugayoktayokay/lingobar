import Foundation

public enum AppLanguage: String, CaseIterable, Codable, Sendable {
    case system
    case tr
    case en
}

public struct LingoBarSettings: Codable, Equatable, Sendable {
    public var language: AppLanguage
    public var targetLanguage: TargetLanguage
    public var backend: TranslationBackend
    public var llmEndpoint: String
    public var llmModel: String
    public var llmAPIKey: String

    public init(
        language: AppLanguage = .system,
        targetLanguage: TargetLanguage = .autoTREN,
        backend: TranslationBackend = .quick,
        llmEndpoint: String = "http://localhost:11434/v1/chat/completions",
        llmModel: String = "qwen2.5:7b",
        llmAPIKey: String = ""
    ) {
        self.language = language
        self.targetLanguage = targetLanguage
        self.backend = backend
        self.llmEndpoint = llmEndpoint
        self.llmModel = llmModel
        self.llmAPIKey = llmAPIKey
    }
}

public final class SettingsStore {
    private let defaults: UserDefaults
    private let key = "dev.tugayoktayokay.lingobar.settings.v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> LingoBarSettings {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(LingoBarSettings.self, from: data) else {
            return LingoBarSettings()
        }
        return decoded
    }

    public func save(_ settings: LingoBarSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: key)
        }
    }
}
