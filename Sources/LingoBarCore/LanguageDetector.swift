import Foundation
import NaturalLanguage

public enum TargetLanguage: String, CaseIterable, Codable, Sendable {
    case autoTREN = "auto"
    case en = "en"
    case tr = "tr"
    case de = "de"
    case fr = "fr"
    case es = "es"

    public func label(isTurkish: Bool) -> String {
        switch self {
        case .autoTREN: return isTurkish ? "Otomatik (TR ↔ EN)" : "Auto (TR ↔ EN)"
        case .en: return "English"
        case .tr: return "Türkçe"
        case .de: return "Deutsch"
        case .fr: return "Français"
        case .es: return "Español"
        }
    }
}

public enum RewriteStyle: String, CaseIterable, Codable, Sendable {
    case translate
    case professional
    case concise

    public func label(isTurkish: Bool) -> String {
        switch self {
        case .translate: return isTurkish ? "Çevir" : "Translate"
        case .professional: return isTurkish ? "Profesyonel" : "Professional"
        case .concise: return isTurkish ? "Kısa & Net" : "Concise"
        }
    }
}

public enum LanguageDetector {
    /// Offline Apple NaturalLanguage detector.
    public static func detectISO(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "en" }

        // Fast check for Turkish-specific characters
        let turkishChars = CharacterSet(charactersIn: "çğıöşüÇĞİÖŞÜ")
        if trimmed.unicodeScalars.contains(where: { turkishChars.contains($0) }) {
            return "tr"
        }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        if let lang = recognizer.dominantLanguage {
            return lang.rawValue.lowercased()
        }
        return "en"
    }

    /// Resolves target ISO language code given user preference and source text.
    public static func resolveTarget(preference: TargetLanguage, sourceText: String) -> (sourceISO: String, targetISO: String) {
        let detected = detectISO(sourceText)
        switch preference {
        case .autoTREN:
            return detected.hasPrefix("tr") ? ("tr", "en") : (detected, "tr")
        default:
            return (detected, preference.rawValue)
        }
    }
}
