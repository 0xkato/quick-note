import AppKit
import XCTest
@testable import QuickNote

@MainActor
final class NotepadTests: XCTestCase {
    func withPad(_ body: (NotepadController, NoteStore) throws -> Void) throws {
        _ = NSApplication.shared
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = NoteStore(url: directory.appendingPathComponent("Note.txt"))
        try store.save("A first line\n")
        defer { try? FileManager.default.removeItem(at: directory) }
        let pad = NotepadController(store: store)
        defer { pad.dismiss() }
        try body(pad, store)
    }

    func testToggleFocusesEditorAndPreservesEditAndCaret() throws {
        try withPad { pad, store in
            pad.toggle()
            XCTAssertTrue(pad.panel.isVisible)
            XCTAssertTrue(pad.panel.firstResponder === pad.editor)
            XCTAssertEqual(pad.editor.string, "A first line\n")
            pad.editor.insertText("Another thought", replacementRange: NSRange(location: NSNotFound, length: 0))
            pad.editor.setSelectedRange(NSRange(location: 2, length: 0))
            pad.toggle()
            XCTAssertFalse(pad.panel.isVisible)
            XCTAssertEqual(try store.load(), "A first line\nAnother thought")
            pad.toggle()
            XCTAssertEqual(pad.editor.selectedRange(), NSRange(location: 2, length: 0))
        }
    }

    func testLosingKeyWindowHidesAndFlushesPendingEdits() throws {
        try withPad { pad, store in
            pad.toggle()
            pad.editor.insertText("Last keystroke", replacementRange: NSRange(location: NSNotFound, length: 0))
            NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: pad.panel)
            XCTAssertFalse(pad.panel.isVisible)
            XCTAssertEqual(try store.load(), "A first line\nLast keystroke")
        }
    }

    func testMenuBarPencilShowsThenHidesWithTwoClicks() throws {
        try withPad { pad, store in
            let delegate = AppDelegate(pad: pad)
            delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
            let item = try XCTUnwrap(delegate.statusItem)
            defer { NSStatusBar.system.removeStatusItem(item) }
            let button = try XCTUnwrap(item.button)
            XCTAssertNil(item.menu, "A primary click must reach the toggle directly")
            XCTAssertFalse(pad.panel.isVisible, "The first tap after startup should open the pad")
            button.performClick(nil)
            XCTAssertTrue(pad.panel.isVisible)
            pad.editor.insertText("Saved on the second click", replacementRange: NSRange(location: NSNotFound, length: 0))
            button.performClick(nil)
            XCTAssertFalse(pad.panel.isVisible)
            XCTAssertEqual(try store.load(), "A first line\nSaved on the second click")
        }
    }

    func testTypingAutosavesWhilePanelIsStillOpen() throws {
        try withPad { pad, store in
            pad.toggle()
            pad.editor.insertText("Still writing", replacementRange: NSRange(location: NSNotFound, length: 0))
            let deadline = Date().addingTimeInterval(2)
            let expected = "A first line\nStill writing"
            while try store.load() != expected && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            XCTAssertEqual(try store.load(), expected)
            XCTAssertTrue(pad.panel.isVisible)
        }
    }

    func testCommandFShowsInlineFindAndEscapeDismissesPanel() throws {
        try withPad { pad, _ in
            pad.toggle()
            let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                timestamp: 0, windowNumber: pad.panel.windowNumber, context: nil,
                characters: "f", charactersIgnoringModifiers: "f", isARepeat: false, keyCode: 3))
            XCTAssertTrue(pad.panel.performKeyEquivalent(with: event))
            XCTAssertEqual(pad.editor.enclosingScrollView?.isFindBarVisible, true)
            let escape = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: 0, windowNumber: pad.panel.windowNumber, context: nil,
                characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53))
            pad.panel.sendEvent(escape)
            XCTAssertFalse(pad.panel.isVisible)
        }
    }
}
