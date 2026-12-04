import AppKit
import SwiftUI
import Carbon

@main
struct LingoBarMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover?
    private var state: AppState!
    private var eventMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        state = AppState()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusIcon(active: false)
        if let button = statusItem.button {
            button.action = #selector(togglePopover(_:))
            button.target = self
        }

        state.onActivityChanged = { [weak self] active in
            self?.updateStatusIcon(active: active)
        }

        // Global shortcut: Option + Shift + T (keyCode 17 = 'T')
        GlobalHotKeyManager.shared.register(
            keyCode: 17,
            modifiers: UInt32(optionKey | shiftKey)
        ) { [weak self] in
            self?.state.triggerQuickHotkeyTranslation()
        }
    }

    private func updateStatusIcon(active: Bool) {
        guard let button = statusItem.button else { return }
        let symbolName = active ? "ellipsis.bubble.fill" : "character.book.closed"
        button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "LingoBar")
        button.image?.isTemplate = true
        button.title = active ? " …" : ""
    }

    @objc private func togglePopover(_ sender: Any?) {
        if let pop = popover, pop.isShown {
            closePopover()
            return
        }

        state.refreshSystemStatus()
        let pop = ensurePopover()
        guard let button = statusItem.button else { return }
        pop.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApplication.shared.activate(ignoringOtherApps: true)

        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closePopover()
        }
    }

    private func ensurePopover() -> NSPopover {
        if let existing = popover { return existing }
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = false
        pop.delegate = self
        pop.contentSize = NSSize(width: 380, height: 500)
        let host = NSHostingController(rootView: PopoverView(state: state))
        host.sizingOptions = .preferredContentSize
        pop.contentViewController = host
        popover = pop
        return pop
    }

    private func closePopover() {
        popover?.performClose(nil)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
