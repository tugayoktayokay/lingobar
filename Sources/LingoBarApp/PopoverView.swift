import SwiftUI
import AppKit
import LingoBarCore

struct PopoverView: View {
    @ObservedObject var state: AppState
    @State private var selectedTab: Tab = .translate

    enum Tab: Hashable {
        case translate, settings, about
    }

    private var lang: AppLanguage { state.settings.language }
    private var isTR: Bool { L10n.isTurkish(lang) }

    var body: some View {
        VStack(spacing: 0) {
            header
            UpdateBannerView(isTurkish: isTR)
            Divider()

            Group {
                switch selectedTab {
                case .translate: translatorView
                case .settings: settingsView
                case .about: aboutView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
            footer
        }
        .frame(width: 410, height: 510)
        .background(.thickMaterial)
        .scrollIndicators(.hidden)
    }

    // MARK: - Header
    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "character.book.closed.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                Text("LingoBar")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)

                Spacer()

                Text(state.detectedPairLabel)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Color.accentColor.gradient, in: Capsule())
            }

            HStack(spacing: 6) {
                tabPill(.translate, icon: "character.bubble", title: L10n.t("Çeviri", "Translate", lang: lang))
                tabPill(.settings, icon: "slider.horizontal.3", title: L10n.t("Ayarlar", "Settings", lang: lang))
                tabPill(.about, icon: "info.circle", title: L10n.t("Hakkında", "About", lang: lang))
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private func tabPill(_ target: Tab, icon: String, title: String) -> some View {
        let active = selectedTab == target
        return Button {
            selectedTab = target
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: active ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(active ? AnyShapeStyle(Color.accentColor.gradient) : AnyShapeStyle(Color.primary.opacity(0.06)))
            .foregroundStyle(active ? Color.white : Color.primary.opacity(0.82))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        HStack {
            Text("v\(L10n.appVersion)")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.primary.opacity(0.65))
            Spacer()
            Button(L10n.t("Çıkış", "Quit", lang: lang)) {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.primary.opacity(0.75))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Main Translator View
    private var translatorView: some View {
        VStack(spacing: 9) {
            // Target + Style + Paste Controls
            HStack(spacing: 6) {
                Picker("", selection: Binding(
                    get: { state.settings.targetLanguage },
                    set: { v in state.updateSettings { $0.targetLanguage = v } }
                )) {
                    ForEach(TargetLanguage.allCases, id: \.self) { t in
                        Text(t.label(isTurkish: isTR)).tag(t)
                    }
                }
                .labelsHidden()
                .controlSize(.small)

                if state.settings.backend == .localOrCustomLLM {
                    Picker("", selection: $state.style) {
                        ForEach(RewriteStyle.allCases, id: \.self) { st in
                            Text(st.label(isTurkish: isTR)).tag(st)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                }

                Spacer(minLength: 4)

                Button {
                    state.pasteFromClipboardAndTranslate()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "doc.on.clipboard")
                        Text(L10n.t("Panodan", "Paste", lang: lang))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help(L10n.t("Panodaki metni yapıştırıp hemen çevir", "Paste from clipboard & translate", lang: lang))
            }
            .padding(.horizontal, 12)
            .padding(.top, 9)

            // Input Box
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(L10n.t("Kaynak Metin", "Source Text", lang: lang))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    if !state.sourceText.isEmpty {
                        Button(L10n.t("Temizle", "Clear", lang: lang)) {
                            state.clearAll()
                        }
                        .font(.system(size: 10))
                        .buttonStyle(.plain)
                        .foregroundColor(.secondary)
                    }
                }

                TextEditor(text: $state.sourceText)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(height: 120)
                    .background(Color.primary.opacity(0.09))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .padding(.horizontal, 12)

            // Translate Action Row
            HStack(spacing: 8) {
                Button {
                    state.translateNow()
                } label: {
                    HStack(spacing: 6) {
                        if state.isTranslating {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(L10n.t("Çevir (⌘↩)", "Translate (⌘↩)", lang: lang))
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(state.isTranslating || state.sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    state.swapTexts()
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 12))
                        .padding(.vertical, 6)
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.bordered)
                .disabled(state.outputText.isEmpty)
                .help(L10n.t("Sonucu girdi yap ve tersine çevir", "Swap & reverse translate", lang: lang))
            }
            .padding(.horizontal, 12)

            // Output Box
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(L10n.t("Çeviri", "Translation", lang: lang))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    if state.copiedToast {
                        Text(L10n.t("Kopyalandı ✓", "Copied ✓", lang: lang))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.green)
                    }
                    Button {
                        state.copyOutput()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "doc.on.doc")
                            Text(L10n.t("Kopyala", "Copy", lang: lang))
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(state.outputText.isEmpty ? Color.primary.opacity(0.45) : Color.primary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Color.primary.opacity(0.09), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.outputText.isEmpty)
                }

                if let err = state.errorMessage {
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(8)
                        .background(Color.red.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    ScrollView {
                        Text(state.outputText.isEmpty
                             ? L10n.t("Çeviri burada görünecek...", "Translation will appear here...", lang: lang)
                             : state.outputText)
                            .font(.system(size: 13))
                            .foregroundStyle(state.outputText.isEmpty ? Color.primary.opacity(0.6) : Color.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                    .background(Color.primary.opacity(0.09))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Settings View
    private var settingsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.t("Arayüz Dili", "UI Language", lang: lang)).font(.system(size: 12))
                    Spacer()
                    Picker("", selection: Binding(
                        get: { state.settings.language },
                        set: { v in state.updateSettings { $0.language = v } }
                    )) {
                        Text(L10n.t("Sistem", "System", lang: lang)).tag(AppLanguage.system)
                        Text("Türkçe").tag(AppLanguage.tr)
                        Text("English").tag(AppLanguage.en)
                    }
                    .labelsHidden()
                    .frame(width: 120)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("Çeviri Motoru", "Translation Engine", lang: lang))
                        .font(.system(size: 12, weight: .medium))
                    Picker("", selection: Binding(
                        get: { state.settings.backend },
                        set: { v in state.updateSettings { $0.backend = v } }
                    )) {
                        Text(L10n.t("Hızlı (Anahtarsız)", "Quick (Zero-Key)", lang: lang)).tag(TranslationBackend.quick)
                        Text(L10n.t("Yerel / Özel LLM", "Local / Custom LLM", lang: lang)).tag(TranslationBackend.localOrCustomLLM)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }

                if state.settings.backend == .localOrCustomLLM {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("OpenAI-Compatible Endpoint").font(.system(size: 10.5)).foregroundColor(.secondary)
                        HStack(spacing: 6) {
                            TextField("http://localhost:11434/v1/chat/completions", text: Binding(
                                get: { state.settings.llmEndpoint },
                                set: { v in state.updateSettings { $0.llmEndpoint = v } }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)

                            Button {
                                state.autoDiscoverLocalLLM()
                            } label: {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .font(.system(size: 10.5))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(state.isLoadingModels)
                            .help(L10n.t("Yerel LLM sunucularını tara (Ollama / LM Studio / MLX)", "Auto-discover local LLM servers", lang: lang))
                        }

                        Text("Model").font(.system(size: 10.5)).foregroundColor(.secondary)
                        HStack(spacing: 6) {
                            TextField("qwen2.5:7b", text: Binding(
                                get: { state.settings.llmModel },
                                set: { v in state.updateSettings { $0.llmModel = v } }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)

                            Button {
                                state.fetchAvailableModels()
                            } label: {
                                if state.isLoadingModels {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 10.5))
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(state.isLoadingModels)
                            .help(L10n.t("Endpoint'teki alt modelleri çek", "Fetch models from endpoint", lang: lang))
                        }

                        if !state.availableModels.isEmpty {
                            Picker(L10n.t("Bulunan Modeller", "Detected Models", lang: lang), selection: Binding(
                                get: { state.settings.llmModel },
                                set: { v in state.updateSettings { $0.llmModel = v } }
                            )) {
                                ForEach(state.availableModels, id: \.self) { m in
                                    Text(m).tag(m)
                                }
                            }
                            .font(.system(size: 11))
                        }

                        if let status = state.modelFetchStatus {
                            Text(status)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }

                        Text(L10n.t("API Key (Keychain'de şifreli saklanır)", "API Key (stored in macOS Keychain)", lang: lang))
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                        SecureField("sk-...", text: Binding(
                            get: { state.settings.llmAPIKey },
                            set: { v in state.updateSettings { $0.llmAPIKey = v } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                    }
                    .onAppear {
                        if state.availableModels.isEmpty {
                            state.fetchAvailableModels()
                        }
                    }
                }

                Divider().opacity(0.4)

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("Kurulum & Kısayollar", "Setup & Shortcuts", lang: lang))
                        .font(.system(size: 12, weight: .semibold))

                    HStack {
                        Label(L10n.t("Hızlı Çeviri Kısayolu", "Quick Translate Shortcut", lang: lang), systemImage: "keyboard")
                            .font(.system(size: 11.5))
                        Spacer()
                        Text("⌥ ⇧ T")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }

                    HStack {
                        Image(systemName: state.accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(state.accessibilityGranted ? .green : .orange)
                            .font(.system(size: 11))
                        Text(L10n.t("Erişilebilirlik (Seçili Metin)", "Accessibility (Selected Text)", lang: lang))
                            .font(.system(size: 11.5))
                        Spacer()
                        if !state.accessibilityGranted {
                            Button(L10n.t("İzin Ver", "Grant", lang: lang)) {
                                state.requestAccessibilityPermission()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        } else {
                            Text(L10n.t("Aktif", "Granted", lang: lang))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(.green)
                        }
                    }

                    HStack {
                        Image(systemName: state.isInApplicationsFolder ? "checkmark.circle.fill" : "info.circle.fill")
                            .foregroundColor(state.isInApplicationsFolder ? .green : .secondary)
                            .font(.system(size: 11))
                        Text(state.isInApplicationsFolder
                             ? L10n.t("/Applications içinde kurulu", "Installed in /Applications", lang: lang)
                             : L10n.t("Girişte başlatma için /Applications'a taşıyın", "Move to /Applications for Login Item", lang: lang))
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                }

                Divider().opacity(0.4)

                Toggle(L10n.t("Oturum açıldığında başlat", "Launch at login", lang: lang), isOn: Binding(
                    get: { state.launchAtLogin },
                    set: { state.setLaunchAtLogin($0) }
                ))
                .font(.system(size: 12))

                if let loginErr = state.launchAtLoginError {
                    Text(loginErr)
                        .font(.system(size: 10.5))
                        .foregroundColor(.orange)
                }
            }
            .padding(14)
        }
    }

    // MARK: - About View
    private var aboutView: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "character.book.closed.fill")
                .font(.system(size: 38, weight: .semibold))
                .foregroundColor(.accentColor)
            Text("LingoBar v\(L10n.appVersion)")
                .font(.system(size: 16, weight: .bold))
            Text(L10n.t(
                "Ağır çeviri uygulamalarının yerine ultra hafif, akıllı TR↔EN çeviri ve yerel LLM ton parlatıcı.",
                "Ultra-lightweight native macOS menu bar translator & local LLM tone polisher.",
                lang: lang
            ))
            .font(.system(size: 12))
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)

            UpdateCheckButton(isTurkish: isTR)

            Button {
                NSWorkspace.shared.open(L10n.repoURL)
            } label: {
                Label("GitHub · tugayoktayokay/lingobar", systemImage: "arrow.up.right.square")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Text("MIT License · Tugay Oktay Okay")
                .font(.system(size: 10))
                .foregroundColor(.secondary)
            Spacer()
        }
        .padding()
    }
}
