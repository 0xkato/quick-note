import AppKit

@main
enum QuickNoteApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let pad = NotepadController(store: .standard, frameName: "QuickNotePanel")
        let delegate = AppDelegate(pad: pad)
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
