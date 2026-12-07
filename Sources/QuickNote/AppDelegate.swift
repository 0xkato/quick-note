import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let pad: NotepadController
    private var shortcut: GlobalShortcut?
    private(set) var statusItem: NSStatusItem?
    private let statusMenu = NSMenu()

    init(pad: NotepadController) {
        self.pad = pad
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        shortcut = GlobalShortcut { [weak self] in self?.pad.toggle() }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.and.pencil", accessibilityDescription: "Quick Note")
        item.button?.toolTip = shortcut == nil ? "Toggle Quick Note · F19 unavailable" : "Toggle Quick Note (F19)"
        item.button?.target = self
        item.button?.action = #selector(clickPencil(_:))
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        pad.toggleButton = item.button
        if shortcut == nil {
            let unavailable = statusMenu.addItem(withTitle: "F19 is unavailable", action: nil, keyEquivalent: "")
            unavailable.isEnabled = false
            statusMenu.addItem(.separator())
        }
        let quit = statusMenu.addItem(withTitle: "Quit Quick Note", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        statusItem = item
    }

    @objc private func clickPencil(_ button: NSStatusBarButton) {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control)) {
            pad.dismiss()
            NSMenu.popUpContextMenu(statusMenu, with: event, for: button)
        } else {
            pad.toggle()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        pad.show()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if pad.flush() { return .terminateNow }
        pad.show()
        return .terminateCancel
    }
}
