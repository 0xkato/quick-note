import AppKit

@MainActor
final class NotepadController: NSObject, NSWindowDelegate, NSTextViewDelegate {
    let panel: NotePanel
    let editor = NSTextView()
    weak var toggleButton: NSStatusBarButton?
    private let store: NoteStore
    private var outsideClickMonitor: Any?
    private var saveTimer: Timer?
    private var dirty = false
    private var loaded = false

    init(store: NoteStore, frameName: String? = nil) {
        self.store = store
        panel = NotePanel(contentRect: NSRect(x: 0, y: 0, width: 430, height: 254),
                          styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
                          backing: .buffered, defer: false)
        super.init()
        panel.title = "Quick Note"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentMinSize = NSSize(width: 290, height: 140)
        panel.delegate = self
        panel.onDismiss = { [weak self] in self?.dismiss() }

        let scroll = NSScrollView(frame: panel.contentView!.bounds)
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.findBarPosition = .aboveContent
        editor.frame = NSRect(origin: .zero, size: scroll.contentSize)
        editor.isRichText = false
        editor.importsGraphics = false
        editor.allowsUndo = true
        editor.font = .systemFont(ofSize: 16)
        editor.textColor = .textColor
        editor.backgroundColor = .textBackgroundColor
        editor.textContainerInset = NSSize(width: 12, height: 14)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.containerSize = NSSize(width: scroll.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.widthTracksTextView = true
        editor.usesFindBar = true
        editor.isIncrementalSearchingEnabled = true
        editor.setAccessibilityLabel("Note")
        editor.delegate = self
        scroll.documentView = editor
        panel.contentView = scroll
        panel.initialFirstResponder = editor
        panel.noteEditor = editor

        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: frame.maxX - panel.frame.width - 24, y: frame.maxY - 30))
        }
        if let frameName {
            panel.setFrameUsingName(frameName)
            panel.setFrameAutosaveName(frameName)
        }
    }

    func show() {
        if !loaded {
            do {
                editor.string = try store.load()
                editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
                loaded = true
                editor.isEditable = true
                panel.subtitle = ""
            } catch {
                editor.isEditable = false
                panel.subtitle = "Couldn’t open the note. Reopen to retry."
            }
        }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(editor)
        editor.scrollRangeToVisible(editor.selectedRange())
        // A click in a background app's toolbar need not make a new window key.
        if outsideClickMonitor == nil {
            outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
                guard let self, !self.pointerIsOnToggleButton else { return }
                self.dismiss()
            }
        }
    }

    func toggle() {
        if panel.isVisible { dismiss() } else { show() }
    }

    func dismiss() {
        guard panel.isVisible else { return }
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        flush()
        panel.orderOut(nil)
        if editor.enclosingScrollView?.isFindBarVisible == true {
            panel.find(.hideFindInterface)
        }
    }

    private var pointerIsOnToggleButton: Bool {
        guard let button = toggleButton, let window = button.window else { return false }
        let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        return rect.contains(NSEvent.mouseLocation)
    }

    func windowDidResignKey(_ notification: Notification) {
        // Let the pencil handle this click; hiding first would make its action reopen the pad.
        if NSEvent.pressedMouseButtons != 0 && pointerIsOnToggleButton { return }
        dismiss()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        dismiss()
        return false
    }

    func textDidChange(_ notification: Notification) {
        guard loaded else { return }
        dirty = true
        saveTimer?.invalidate()
        let timer = Timer(timeInterval: 0.2, target: self, selector: #selector(saveAfterTyping), userInfo: nil, repeats: false)
        RunLoop.main.add(timer, forMode: .common)
        saveTimer = timer
    }

    @objc private func saveAfterTyping() { flush() }

    @discardableResult
    func flush() -> Bool {
        saveTimer?.invalidate()
        saveTimer = nil
        guard dirty else { return true }
        do {
            try store.save(editor.string)
            dirty = false
            panel.subtitle = ""
            return true
        } catch {
            panel.subtitle = "Unsaved changes · couldn’t write to disk"
            return false
        }
    }
}

final class NotePanel: NSPanel {
    weak var noteEditor: NSTextView?
    var onDismiss: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onDismiss?() }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53,
           (firstResponder as? NSTextInputClient)?.hasMarkedText() != true {
            cancelOperation(nil)
            return
        }
        super.sendEvent(event)
    }

    func find(_ action: NSTextFinder.Action) {
        let item = NSMenuItem()
        item.tag = action.rawValue
        noteEditor?.performTextFinderAction(item)
    }

    // A nonactivating panel takes keyboard focus while the reading app keeps its menu bar.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .control, .option])
        guard modifiers == .command || modifiers == [.command, .shift],
              let key = event.charactersIgnoringModifiers?.lowercased() else {
            return super.performKeyEquivalent(with: event)
        }
        let shifted = modifiers.contains(.shift)
        switch (key, shifted) {
        case ("f", false): find(.showFindInterface)
        case ("g", _): find(shifted ? .previousMatch : .nextMatch)
        case ("w", false): cancelOperation(nil)
        case ("z", _):
            if shifted { firstResponder?.undoManager?.redo() } else { firstResponder?.undoManager?.undo() }
        case ("a", false): return firstResponder?.tryToPerform(#selector(NSText.selectAll(_:)), with: nil) == true
        case ("c", false): return firstResponder?.tryToPerform(#selector(NSText.copy(_:)), with: nil) == true
        case ("v", false): return firstResponder?.tryToPerform(#selector(NSText.paste(_:)), with: nil) == true
        case ("x", false): return firstResponder?.tryToPerform(#selector(NSText.cut(_:)), with: nil) == true
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }
}
