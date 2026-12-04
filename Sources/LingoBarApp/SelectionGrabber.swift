import AppKit
import ApplicationServices

enum SelectionGrabber {
    /// Returns true if Accessibility permission is granted (needed to read selected text from other apps).
    static func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    /// Triggers the native macOS Accessibility permission prompt and opens System Settings if needed.
    @discardableResult
    static func requestAccessibilityPrompt() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Captures the currently selected text from the frontmost app by simulating Cmd+C
    /// without permanently clobbering the user's clipboard. Falls back to current clipboard text.
    static func captureSelectedOrClipboardText() async -> (text: String, fromSelection: Bool) {
        let pb = NSPasteboard.general
        let priorString = pb.string(forType: .string)
        let priorChangeCount = pb.changeCount

        if isAccessibilityGranted() {
            simulateCmdC()
            try? await Task.sleep(nanoseconds: 140_000_000) // 140ms for target app to populate pasteboard
            if pb.changeCount != priorChangeCount,
               let grabbed = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !grabbed.isEmpty {
                // Restore previous clipboard string if it existed so we don't clobber user's clipboard.
                if let priorString {
                    pb.clearContents()
                    pb.setString(priorString, forType: .string)
                }
                return (grabbed, true)
            }
        }

        let fallback = priorString?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (fallback, false)
    }

    private static func simulateCmdC() {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let keyCodeC: CGKeyCode = 8 // 'C'
        if let down = CGEvent(keyboardEventSource: source, virtualKey: keyCodeC, keyDown: true),
           let up = CGEvent(keyboardEventSource: source, virtualKey: keyCodeC, keyDown: false) {
            down.flags = .maskCommand
            up.flags = .maskCommand
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
    }
}
