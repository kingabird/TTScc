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
}
