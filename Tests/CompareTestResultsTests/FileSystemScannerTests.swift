import Foundation
import Testing
@testable import CompareTestResults

@Suite
struct FileSystemScannerTests {
    @Test
    func unionsFilesAndMatchesNestedRelativePaths() throws {
        try withTemporaryRoot { root in
            let first = FolderSource(url: root.appendingPathComponent("one"))
            let second = FolderSource(url: root.appendingPathComponent("two"))
            try create("scene/index.html", in: first, contents: "one")
            try create("scene/index.html", in: second, contents: "two")
            try create("other/index.html", in: first, contents: "other")
            try create("image.SVG", in: second, contents: "<svg/>")
            try create("ignored.txt", in: first, contents: "ignored")
            try create("notes.htm", in: first, contents: "htm")

            let result = FileSystemScanner().scan(folders: [first, second])

            #expect(result.errors.isEmpty)
            #expect(result.files.map(\.id) == ["image.SVG", "notes.htm", "other/index.html", "scene/index.html"])
            #expect(result.files.first { $0.id == "scene/index.html" }?.versions.count == 2)
            #expect(result.files.first { $0.id == "other/index.html" }?.versions[first.id]?.url.lastPathComponent == "index.html")
            #expect(result.files.first { $0.id == "other/index.html" }?.versions[second.id] == nil)
            #expect(result.files.first { $0.id == "other/index.html" }?.name == "index.html")
        }
    }

    @Test
    func duplicateBasenamesInDifferentDirectoriesStayDistinct() throws {
        try withTemporaryRoot { root in
            let folder = FolderSource(url: root.appendingPathComponent("folder"))
            try create("a/main.html", in: folder, contents: "a")
            try create("b/main.html", in: folder, contents: "b")

            let result = FileSystemScanner().scan(folders: [folder])

            #expect(result.files.map(\.id) == ["a/main.html", "b/main.html"])
        }
    }

    @Test
    func includesPNGFilesAndMatchesThemByRelativePath() throws {
        try withTemporaryRoot { root in
            let first = FolderSource(url: root.appendingPathComponent("one"))
            let second = FolderSource(url: root.appendingPathComponent("two"))
            try create("screens/Screen.PNG", in: first, contents: "first")
            try create("screens/Screen.PNG", in: second, contents: "second")
            try create("screens/Preview.png", in: second, contents: "second")
            try create("screens/ignored.jpg", in: first, contents: "ignored")

            let result = FileSystemScanner().scan(folders: [first, second])

            #expect(result.errors.isEmpty)
            #expect(result.files.map(\.id) == ["screens/Preview.png", "screens/Screen.PNG"])
            #expect(result.files.first { $0.id == "screens/Screen.PNG" }?.versions.count == 2)
            #expect(result.files.first { $0.id == "screens/Preview.png" }?.versions.count == 1)
        }
    }

    @Test
    func hiddenFilesAreIgnored() throws {
        try withTemporaryRoot { root in
            let folder = FolderSource(url: root.appendingPathComponent("folder"))
            try create("visible.html", in: folder, contents: "yes")
            try create(".hidden.html", in: folder, contents: "no")
            try create(".private/secret.svg", in: folder, contents: "no")

            let result = FileSystemScanner().scan(folders: [folder])

            #expect(result.files.map(\.id) == ["visible.html"])
        }
    }

    @Test
    func missingFolderReturnsErrorWithoutLosingOtherResults() throws {
        try withTemporaryRoot { root in
            let existing = FolderSource(url: root.appendingPathComponent("existing"))
            let missing = FolderSource(url: root.appendingPathComponent("missing"))
            try create("index.html", in: existing, contents: "ok")

            let result = FileSystemScanner().scan(folders: [missing, existing])

            #expect(result.files.map(\.id) == ["index.html"])
            #expect(result.errors.map(\.folderID) == [missing.id])
        }
    }

    @Test
    func versionMetadataIsRead() throws {
        try withTemporaryRoot { root in
            let folder = FolderSource(url: root.appendingPathComponent("folder"))
            let file = try create("index.html", in: folder, contents: "12345")

            let result = FileSystemScanner().scan(folders: [folder])
            let version = result.files.first?.versions[folder.id]

            #expect(version?.fileSize == 5)
            #expect(version?.modificationDate != nil)
            #expect(version?.url == file.standardizedFileURL)
        }
    }

    private func withTemporaryRoot(_ body: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("CompareTestResultsTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try body(root)
    }

    @discardableResult
    private func create(_ relativePath: String, in folder: FolderSource, contents: String) throws -> URL {
        let url = folder.url.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(contents.utf8).write(to: url)
        return url
    }
}
