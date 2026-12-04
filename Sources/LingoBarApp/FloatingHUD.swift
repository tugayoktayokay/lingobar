import AppKit
import SwiftUI

enum HUDContent: Equatable {
    case loading(title: String, subtitle: String)
    case result(pair: String, translated: String, copyLabel: String, closeLabel: String)
    case toast(icon: String, message: String, isError: Bool)
}

@MainActor
final class FloatingHUDController {
    static let shared = FloatingHUDController()

    private var panel: NSPanel?
    private var dismissWork: DispatchWorkItem?
    private var onCopyAction: (() -> Void)?

    func showLoading(title: String, subtitle: String) {
        dismissWork?.cancel()
        onCopyAction = nil
        present(content: .loading(title: title, subtitle: subtitle), width: 320, height: 68, autoDismissAfter: nil)
    }

    func showResult(pair: String, translated: String, copyLabel: String, closeLabel: String, onCopy: @escaping () -> Void) {
        dismissWork?.cancel()
        onCopyAction = onCopy
        let estimatedLines = max(2, min(8, (translated.count / 48) + 1))
        let height = CGFloat(86 + estimatedLines * 18)
        present(
            content: .result(pair: pair, translated: translated, copyLabel: copyLabel, closeLabel: closeLabel),
            width: 420,
            height: min(260, height),
            autoDismissAfter: 12.0
        )
    }

    func showToast(icon: String, message: String, isError: Bool = false, duration: TimeInterval = 2.0) {
        dismissWork?.cancel()
        onCopyAction = nil
        present(content: .toast(icon: icon, message: message, isError: isError), width: 320, height: 52, autoDismissAfter: duration)
    }

    func dismiss() {
        dismissWork?.cancel()
        dismissWork = nil
        panel?.orderOut(nil)
    }

    private func present(content: HUDContent, width: CGFloat, height: CGFloat, autoDismissAfter: TimeInterval?) {
        let p = ensurePanel()
        let view = HUDView(
            content: content,
            onCopy: { [weak self] in
                self?.onCopyAction?()
                self?.dismiss()
            },
            onClose: { [weak self] in
                self?.dismiss()
            }
        )
        p.contentView = NSHostingView(rootView: view)

        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            let x = visible.midX - width / 2
            let y = visible.maxY - height - 18
            p.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
        }
        p.orderFrontRegardless()

        if let delay = autoDismissAfter {
            let work = DispatchWorkItem { [weak self] in
                self?.dismiss()
            }
            dismissWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 68),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isFloatingPanel = true
        p.level = .statusBar
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.isMovableByWindowBackground = true
        panel = p
        return p
    }
}

private struct HUDView: View {
    let content: HUDContent
    let onCopy: () -> Void
    let onClose: () -> Void

    var body: some View {
        Group {
            switch content {
            case let .loading(title, subtitle):
                HStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.small)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 13, weight: .semibold))
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            case let .result(pair, translated, copyLabel, closeLabel):
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("LingoBar · \(pair)", systemImage: "character.book.closed")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                        Spacer()
                        Button(copyLabel, action: onCopy)
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        Button(closeLabel, action: onClose)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                    ScrollView {
                        Text(translated)
                            .font(.system(size: 13))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(14)

            case let .toast(icon, message, isError):
                HStack(spacing: 10) {
                    Image(systemName: icon)
                        .foregroundStyle(isError ? Color.red : Color.green)
                    Text(message)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.14), lineWidth: 1)
        )
    }
}
