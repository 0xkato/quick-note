import XCTest
@testable import QuickNote

final class NoteStoreTests: XCTestCase {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    var file: URL { directory.appendingPathComponent("Quick Note/Note.txt") }

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    func testMissingNoteStartsEmpty() throws {
        XCTAssertEqual(try NoteStore(url: file).load(), "")
    }

    func testNewProcessCanReadLatestEditIncludingEmptyText() throws {
        let store = NoteStore(url: file)
        for edit in ["first thought", "Æble 🍎\nsecond thought", ""] {
            try store.save(edit)
            XCTAssertEqual(try NoteStore(url: file).load(), edit)
            XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), edit)
        }
    }

    func testUnreadableNoteIsReportedAndPreserved() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = Data([0xff, 0xfd])
        try original.write(to: file)
        XCTAssertThrowsError(try NoteStore(url: file).load())
        XCTAssertEqual(try Data(contentsOf: file), original)
    }
}
