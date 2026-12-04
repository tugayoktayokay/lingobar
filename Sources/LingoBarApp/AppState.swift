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
    @Published var isTranslating: Bool = false {
        didSet { onActivityChanged?(isTranslating) }
    }
    @Published var errorMessage: String?
    @Published var copiedToast: Bool = false
    @Published var launchAtLogin: Bool = false
    @Published var launchAtLoginError: String?
    @Published var accessibilityGranted: Bool = false
    @Published var isInApplicationsFolder: Bool = false
    @Published var availableModels: [String] = []
    @Published var isLoadingModels: Bool = false
    @Published var modelFetchStatus: String?

    var onActivityChanged: ((Bool) -> Void)?

    private let store = SettingsStore()
    private var activeTask: Task<Void, Never>?
    private var permissionPollTask: Task<Void, Never>?
    private var axObserver: NSObjectProtocol?

    init() {
        self.settings = store.load()
        self.launchAtLogin = Self.readLaunchAtLogin()
        refreshSystemStatus()

        axObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 200_000_000)
                self?.refreshSystemStatus()
            }
        }
    }

    deinit {
        permissionPollTask?.cancel()
        if let axObserver {
            DistributedNotificationCenter.default().removeObserver(axObserver)
        }
    }

    func refreshSystemStatus() {
        let granted = SelectionGrabber.isAccessibilityGranted()
        accessibilityGranted = granted
        if granted {
            permissionPollTask?.cancel()
            permissionPollTask = nil
        }
        isInApplicationsFolder = Bundle.main.bundlePath.hasPrefix("/Applications/")
        launchAtLogin = Self.readLaunchAtLogin()
    }

    func requestAccessibilityPermission() {
        let alreadyGranted = SelectionGrabber.requestAccessibilityPrompt()
        accessibilityGranted = alreadyGranted
        guard !alreadyGranted else { return }

        SelectionGrabber.openAccessibilitySettings()
        permissionPollTask?.cancel()
        permissionPollTask = Task { [weak self] in
            for _ in 0..<60 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                let granted = SelectionGrabber.isAccessibilityGranted()
                await MainActor.run {
                    self?.accessibilityGranted = granted
                }
                if granted { return }
            }
        }
    }

    func openAccessibilitySettings() {
        SelectionGrabber.openAccessibilitySettings()
    }

    func updateSettings(_ transform: (inout LingoBarSettings) -> Void) {
        transform(&settings)
        store.save(settings)
    }

    func fetchAvailableModels() {
        guard !isLoadingModels else { return }
        let lang = settings.language
        let endpoint = settings.llmEndpoint
        let key = settings.llmAPIKey
        isLoadingModels = true
        modelFetchStatus = nil

        Task { [weak self] in
            let models = (try? await TranslationEngine.fetchModels(endpoint: endpoint, apiKey: key)) ?? []
            await MainActor.run {
                guard let self else { return }
                self.isLoadingModels = false
                self.availableModels = models
                if models.isEmpty {
                    self.modelFetchStatus = L10n.t("Model bulunamadı — sunucu/key kontrol edin", "No models found — check endpoint/key", lang: lang)
                } else {
                    self.modelFetchStatus = L10n.t("\(models.count) model bulundu", "\(models.count) models found", lang: lang)
                    if !models.contains(self.settings.llmModel), let first = models.first {
                        self.updateSettings { $0.llmModel = first }
                    }
                }
            }
        }
    }

    func autoDiscoverLocalLLM() {
        guard !isLoadingModels else { return }
        let lang = settings.language
        isLoadingModels = true
        modelFetchStatus = L10n.t("Yerel sunucular taranıyor...", "Scanning local servers...", lang: lang)

        Task { [weak self] in
            let discovered = await TranslationEngine.discoverLocalServer()
            await MainActor.run {
                guard let self else { return }
                self.isLoadingModels = false
                if let found = discovered {
                    self.availableModels = found.models
                    self.updateSettings {
                        $0.llmEndpoint = found.endpoint
                        if let first = found.models.first {
                            $0.llmModel = first
                        }
                    }
                    self.modelFetchStatus = L10n.t("\(found.models.count) yerel model yakalandı", "Found \(found.models.count) local models", lang: lang)
                } else {
                    self.modelFetchStatus = L10n.t("Açık yerel sunucu bulunamadı (11434/1234/8080/8000)", "No local LLM server running", lang: lang)
                }
            }
        }
    }

    /// Triggered by global hotkey (⌥⇧T): captures selected text (or clipboard),
    /// displays a live Floating Activity HUD, translates, and shows the result card.
    func triggerQuickHotkeyTranslation() {
        let lang = settings.language
        NSSound(named: "Tink")?.play()
        FloatingHUDController.shared.showLoading(
            title: L10n.t("Çevriliyor...", "Translating...", lang: lang),
            subtitle: L10n.t("Seçili metin veya pano okunuyor", "Reading selection or clipboard", lang: lang)
        )

        activeTask?.cancel()
        activeTask = Task {
            let captured = await SelectionGrabber.captureSelectedOrClipboardText()
            guard !Task.isCancelled else { return }

            guard !captured.text.isEmpty else {
                FloatingHUDController.shared.showToast(
                    icon: "exclamationmark.triangle.fill",
                    message: L10n.t("Çevrilecek metin bulunamadı. Önce metin seçin veya kopyalayın.", "No text selected or in clipboard.", lang: lang),
                    isError: true,
                    duration: 2.4
                )
                return
            }

            self.sourceText = captured.text
            self.isTranslating = true
            self.errorMessage = nil

            let preview = String(captured.text.prefix(48))
            FloatingHUDController.shared.showLoading(
                title: L10n.t("Çevriliyor...", "Translating...", lang: lang),
                subtitle: preview
            )

            do {
                let res = try await TranslationEngine.translate(
                    text: captured.text,
                    targetPreference: settings.targetLanguage,
                    style: style,
                    settings: settings
                )
                guard !Task.isCancelled else { return }
                self.outputText = res.translatedText
                let pair = "\(res.detectedSourceISO.uppercased()) → \(res.targetISO.uppercased())"
                self.detectedPairLabel = pair
                self.isTranslating = false
                NSSound(named: "Pop")?.play()

                FloatingHUDController.shared.showResult(
                    pair: pair,
                    translated: res.translatedText,
                    copyLabel: L10n.t("Kopyala", "Copy", lang: lang),
                    closeLabel: L10n.t("Kapat", "Close", lang: lang),
                    onCopy: { [weak self] in
                        self?.copyOutput()
                        FloatingHUDController.shared.showToast(
                            icon: "checkmark.circle.fill",
                            message: L10n.t("Çeviri panoya kopyalandı", "Translation copied", lang: lang)
                        )
                    }
                )
            } catch {
                guard !Task.isCancelled else { return }
                self.errorMessage = error.localizedDescription
                self.isTranslating = false
                FloatingHUDController.shared.showToast(
                    icon: "xmark.octagon.fill",
                    message: error.localizedDescription,
                    isError: true,
                    duration: 3.0
                )
            }
        }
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
        launchAtLoginError = nil
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                launchAtLoginError = L10n.t(
                    "Girişte başlatma için uygulamayı /Applications içine taşıyın.",
                    "Move the app to /Applications to enable Launch at Login.",
                    lang: settings.language
                )
            }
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
