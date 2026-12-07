import AppKit
import Carbon
import XCTest
@testable import QuickNote

@MainActor
final class GlobalShortcutTests: XCTestCase {
    func testTwoShortcutTapsShowThenHideThePanel() throws {
        _ = NSApplication.shared
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let pad = NotepadController(store: NoteStore(url: file))
        defer { pad.dismiss() }

        let shortcut = try XCTUnwrap(GlobalShortcut(keyCode: kVK_F18, modifiers: controlKey | shiftKey | optionKey) {
            pad.toggle()
        })
        defer { withExtendedLifetime(shortcut) {} }
        let readingApp = NSWorkspace.shared.frontmostApplication

        try send(kEventHotKeyReleased, number: GlobalShortcut.id.id + 1)
        XCTAssertFalse(pad.panel.isVisible)
        for expectedVisible in [true, false] {
            try send(kEventHotKeyPressed)
            try send(kEventHotKeyPressed) // A held key can repeat before the user lifts it.
            XCTAssertEqual(pad.panel.isVisible, !expectedVisible)
            try send(kEventHotKeyReleased)
            XCTAssertEqual(pad.panel.isVisible, expectedVisible)
        }
        XCTAssertEqual(NSWorkspace.shared.frontmostApplication?.processIdentifier, readingApp?.processIdentifier)
    }

    private func send(_ kind: Int, number: UInt32 = GlobalShortcut.id.id) throws {
        var id = EventHotKeyID(signature: GlobalShortcut.id.signature, id: number)
        var event: EventRef?
        XCTAssertEqual(CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kind), 0, 0, &event), noErr)
        let keyEvent = try XCTUnwrap(event)
        defer { ReleaseEvent(keyEvent) }
        XCTAssertEqual(SetEventParameter(keyEvent, EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID), MemoryLayout.size(ofValue: id), &id), noErr)
        _ = SendEventToEventTarget(keyEvent, GetApplicationEventTarget())
    }
}
