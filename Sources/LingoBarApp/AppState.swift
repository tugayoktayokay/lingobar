import Foundation
import SwiftUI
import AppKit
import ServiceManagement
import LingoBarCore

@MainActor
final class AppState: ObservableObject {
    @Published var settings: LingoBarSettings
    @Published var sourceText: String = ""
    @Published var outputText: String = ""
    @Published var detectedPairLabel: String = "TR ↔ EN"
    @Published var style: RewriteStyle = .translate
    @Published var isTranslating: Bool = false
    @Published var errorMessage: String?
    @Published var copiedToast: Bool = false
    @Published var launchAtLogin: Bool = false

    private let store = SettingsStore()
    private var activeTask: Task<Void, Never>?

    init() {
        self.settings = store.load()
        self.launchAtLogin = Self.readLaunchAtLogin()
    }

    func updateSettings(_ transform: (inout LingoBarSettings) -> Void) {
        transform(&settings)
        store.save(settings)
    }

    func translateNow() {
        activeTask?.cancel()
        let input = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            outputText = ""
            errorMessage = nil
            return
        }

        isTranslating = true
        errorMessage = nil
        let targetPref = settings.targetLanguage
        let chosenStyle = style
        let currentSettings = settings

        activeTask = Task {
            do {
                let res = try await TranslationEngine.translate(
                    text: input,
                    targetPreference: targetPref,
                    style: chosenStyle,
                    settings: currentSettings
                )
                guard !Task.isCancelled else { return }
                self.outputText = res.translatedText
                self.detectedPairLabel = "\(res.detectedSourceISO.uppercased()) → \(res.targetISO.uppercased())"
                self.isTranslating = false
            } catch {
                guard !Task.isCancelled else { return }
                self.errorMessage = error.localizedDescription
                self.isTranslating = false
            }
        }
    }

    func pasteFromClipboardAndTranslate() {
        if let str = NSPasteboard.general.string(forType: .string) {
            sourceText = str.trimmingCharacters(in: .whitespacesAndNewlines)
            translateNow()
        }
    }

    func copyOutput() {
        guard !outputText.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(outputText, forType: .string)
        copiedToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            self?.copiedToast = false
        }
    }

    func swapTexts() {
        guard !outputText.isEmpty else { return }
        let prevOut = outputText
        sourceText = prevOut
        outputText = ""
        translateNow()
    }

    func clearAll() {
        activeTask?.cancel()
        sourceText = ""
        outputText = ""
        errorMessage = nil
        isTranslating = false
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {}
        }
        launchAtLogin = Self.readLaunchAtLogin()
    }

    private static func readLaunchAtLogin() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }
}
