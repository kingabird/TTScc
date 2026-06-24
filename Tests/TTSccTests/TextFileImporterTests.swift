import AppKit
import XCTest
@testable import TTScc

final class TextFileImporterTests: XCTestCase {
    func testLoadUTF8TextFile() throws {
        let fileURL = try makeTextFile(contents: "第一行\n第二行")

        let text = try TextFileImporter.loadText(from: fileURL)

        XCTAssertEqual(text, "第一行\n第二行")
    }

    func testLoadDroppedFileURLData() throws {
        let fileURL = try makeTextFile(contents: "拖拽文本")
        let droppedData = Data(fileURL.absoluteString.utf8)

        let text = try TextFileImporter.loadText(fromDroppedFileURLItem: droppedData)

        XCTAssertEqual(text, "拖拽文本")
    }

    func testLoadRTFFileAsPlainText() throws {
        let fileURL = try makeRTFFile(contents: "富文本\n第二行")

        let text = try TextFileImporter.loadText(from: fileURL)

        XCTAssertEqual(text, "富文本\n第二行")
    }

    private func makeTextFile(contents: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("input.txt")
        try Data(contents.utf8).write(to: fileURL)
        return fileURL
    }

    private func makeRTFFile(contents: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("input.rtf")
        let attributedString = NSAttributedString(string: contents)
        let data = try attributedString.data(
            from: NSRange(location: 0, length: attributedString.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        try data.write(to: fileURL)
        return fileURL
    }
}
