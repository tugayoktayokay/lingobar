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
    private let useKeychain: Bool

    public init(defaults: UserDefaults = .standard, useKeychain: Bool = true) {
        self.defaults = defaults
        self.useKeychain = useKeychain
    }

    public func load() -> LingoBarSettings {
        var settings: LingoBarSettings
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(LingoBarSettings.self, from: data) {
            settings = decoded
        } else {
            settings = LingoBarSettings()
        }

        if useKeychain {
            if !settings.llmAPIKey.isEmpty {
                // Migrate legacy plaintext key from UserDefaults into macOS Keychain.
                KeychainHelper.saveAPIKey(settings.llmAPIKey)
                var scrubbed = settings
                scrubbed.llmAPIKey = ""
                if let cleanData = try? JSONEncoder().encode(scrubbed) {
                    defaults.set(cleanData, forKey: key)
                }
            }
            settings.llmAPIKey = KeychainHelper.loadAPIKey()
        }
        return settings
    }

    public func save(_ settings: LingoBarSettings) {
        var toPersist = settings
        if useKeychain {
            KeychainHelper.saveAPIKey(settings.llmAPIKey)
            toPersist.llmAPIKey = ""
        }
        if let data = try? JSONEncoder().encode(toPersist) {
            defaults.set(data, forKey: key)
        }
    }
}
