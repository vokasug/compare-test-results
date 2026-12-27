import Foundation
import Testing
@testable import CompareTestResults

@Suite
@MainActor
struct StoreTests {
    @Test
    func firstLaunchDoesNotPreloadFolders() {
        let suiteName = "CompareTestResultsStoreTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ComparisonStore(persistence: FolderPersistence(defaults: defaults))

        #expect(store.folders.isEmpty)
        #expect(store.selectedFolderID == nil)
        #expect(store.files.isEmpty)
    }

    @Test
    func initialSelectionAndNavigationIncludeMissingVersions() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            let second = folder("two", in: root)
            try create("a.html", in: first)
            try create("a.html", in: second)
            try create("b.html", in: second)
            let store = ComparisonStore(initialFolders: [first, second], persistence: nil)
            await store.rescan()

            #expect(store.selectedFileID == "a.html")
            #expect(store.selectedFolderID == first.id)
            store.moveHorizontal(1)
            #expect(store.selectedFolderID == second.id)
            store.moveHorizontal(1)
            #expect(store.selectedFolderID == second.id)
            store.moveVertical(1)
            #expect(store.selectedFileID == "b.html")
            #expect(store.selectedVersion != nil)
            store.moveHorizontal(-1)
            #expect(store.selectedFolderID == first.id)
            #expect(store.selectedVersion == nil)
        }
    }

    @Test
    func rescanPreservesSelectionOrChoosesNearestFile() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            try create("a.html", in: first)
            try create("b.html", in: first)
            try create("c.html", in: first)
            let store = ComparisonStore(initialFolders: [first], persistence: nil)
            await store.rescan()
            store.select(fileID: "b.html")
            try create("d.html", in: first)
            await store.rescan()
            #expect(store.selectedFileID == "b.html")

            try FileManager.default.removeItem(at: first.url.appendingPathComponent("b.html"))
            await store.rescan()
            #expect(store.selectedFileID == "c.html")
        }
    }

    @Test
    func reloadTokensAffectSelectedOrAllFolders() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            let second = folder("two", in: root)
            try create("a.html", in: first)
            try create("a.html", in: second)
            let store = ComparisonStore(initialFolders: [first, second], persistence: nil)
            await store.rescan()

            store.reloadSelected()
            #expect(store.reloadTokens[first.id] == 1)
            #expect(store.reloadTokens[second.id] == nil)
            store.select(folderID: second.id)
            store.reloadSelected()
            #expect(store.reloadTokens[second.id] == 1)
        }
    }

    @Test
    func singleModeKeepsContext() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            let second = folder("two", in: root)
            try create("a.html", in: first)
            try create("a.html", in: second)
            let store = ComparisonStore(initialFolders: [first, second], persistence: nil)
            await store.rescan()
            store.select(folderID: second.id)

            store.toggleSingleMode()
            #expect(store.isSingle)
            store.moveHorizontal(-1)
            #expect(store.selectedFolderID == first.id)
            store.perform(.exitSingle)
            #expect(!store.isSingle)
            #expect(store.selectedFolderID == first.id)
            #expect(store.selectedFileID == "a.html")
        }
    }

    @Test
    func doubleClickHeaderExpandsFolderAndRestoresAll() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            let second = folder("two", in: root)
            try create("a.html", in: first)
            try create("a.html", in: second)
            let store = ComparisonStore(initialFolders: [first, second], persistence: nil)
            await store.rescan()

            store.toggleSingleMode(for: second.id)
            #expect(store.isSingle)
            #expect(store.selectedFolderID == second.id)
            #expect(store.selectedFileID == "a.html")

            store.toggleSingleMode(for: second.id)
            #expect(!store.isSingle)
            #expect(store.selectedFolderID == second.id)
            #expect(store.selectedFileID == "a.html")
        }
    }

    @Test
    func folderLimitDuplicatesAndOrdering() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            let second = folder("two", in: root)
            try create("a.html", in: first)
            try create("a.html", in: second)
            let store = ComparisonStore(initialFolders: [first], persistence: nil)
            await store.rescan()

            let duplicateError = await store.addFolder(url: first.url)
            #expect(duplicateError != nil)
            let secondError = await store.addFolder(url: second.url)
            #expect(secondError == nil)
            let addedSecondID = try #require(store.folders.first {
                FolderSource.fileSystemIdentity(for: $0.url) == FolderSource.fileSystemIdentity(for: second.url)
            }?.id)
            store.moveFolder(id: addedSecondID, by: -1)
            #expect(store.folders.map(\.id) == [addedSecondID, first.id])
            #expect(store.selectedFolderID == first.id)

            let third = folder("three", in: root)
            let fourth = folder("four", in: root)
            try FileManager.default.createDirectory(at: third.url, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: fourth.url, withIntermediateDirectories: true)
            let thirdError = await store.addFolder(url: third.url)
            let fourthError = await store.addFolder(url: fourth.url)
            #expect(thirdError == nil)
            #expect(fourthError == nil)
            let fifth = folder("five", in: root)
            try FileManager.default.createDirectory(at: fifth.url, withIntermediateDirectories: true)
            let limitError = await store.addFolder(url: fifth.url)
            #expect(limitError != nil)
            #expect(store.folders.count == 4)
        }
    }

    @Test
    func reorderDuringScanAppliesResultAndStopsSpinner() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            let second = folder("two", in: root)
            try create("a.html", in: first)
            try create("a.html", in: second)
            let control = ControlledScan()
            let store = ComparisonStore(
                initialFolders: [first, second],
                persistence: nil,
                scanProvider: { folders in
                    await control.markStarted()
                    await control.waitForRelease()
                    return FileSystemScanner().scan(folders: folders)
                }
            )

            let scanTask = Task { @MainActor in await store.rescan() }
            await control.waitUntilStarted()
            store.moveFolder(id: second.id, by: -1)
            await control.release()
            await scanTask.value

            #expect(store.folders.map(\.id) == [second.id, first.id])
            #expect(store.files.map(\.id) == ["a.html"])
            #expect(!store.isScanning)
        }
    }

    @Test
    func singleModeAutomaticallyExitsWhenLastFileDisappears() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            try create("a.html", in: first)
            let store = ComparisonStore(initialFolders: [first], persistence: nil)
            await store.rescan()
            store.toggleSingleMode()
            #expect(store.isSingle)

            try FileManager.default.removeItem(at: first.url.appendingPathComponent("a.html"))
            await store.rescan()

            #expect(!store.isSingle)
            #expect(store.selectedFile == nil)
            store.toggleSingleMode()
            #expect(!store.isSingle)
        }
    }

    @Test
    func symbolicLinkCannotAddSameFolderTwice() async throws {
        try await withTemporaryRoot { root in
            let real = folder("real", in: root)
            try create("a.html", in: real)
            let alias = root.appendingPathComponent("alias", isDirectory: true)
            try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: real.url)
            let store = ComparisonStore(initialFolders: [real], persistence: nil)
            await store.rescan()

            let addError = await store.addFolder(url: alias)
            #expect(addError != nil)
            #expect(store.folders.count == 1)

            let replaceError = await store.replaceFolders(with: [real.url, alias])
            #expect(replaceError != nil)
            #expect(store.folders.map(\.id) == [real.id])
        }
    }

    @Test
    func searchControlsVerticalCandidates() async throws {
        try await withTemporaryRoot { root in
            let first = folder("one", in: root)
            try create("alpha.html", in: first)
            try create("beta.html", in: first)
            try create("alphabet.html", in: first)
            let store = ComparisonStore(initialFolders: [first], persistence: nil)
            await store.rescan()
            store.searchText = "alpha"

            store.select(fileID: "alpha.html")
            store.moveVertical(1)
            #expect(store.selectedFileID == "alphabet.html")
            store.moveVertical(1)
            #expect(store.selectedFileID == "alphabet.html")
        }
    }

    private func withTemporaryRoot(_ body: (URL) async throws -> Void) async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("CompareTestResultsStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try await body(root)
    }

    private func folder(_ name: String, in root: URL) -> FolderSource {
        FolderSource(url: root.appendingPathComponent(name, isDirectory: true))
    }

    private func create(_ relativePath: String, in folder: FolderSource) throws {
        let url = folder.url.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data("<html></html>".utf8).write(to: url)
    }
}

private actor ControlledScan {
    private var started = false
    private var released = false
    private var startContinuation: CheckedContinuation<Void, Never>?
    private var releaseContinuation: CheckedContinuation<Void, Never>?

    func markStarted() {
        started = true
        startContinuation?.resume()
        startContinuation = nil
    }

    func waitUntilStarted() async {
        if started { return }
        await withCheckedContinuation { continuation in
            startContinuation = continuation
        }
    }

    func waitForRelease() async {
        if released { return }
        await withCheckedContinuation { continuation in
            releaseContinuation = continuation
        }
    }

    func release() {
        released = true
        releaseContinuation?.resume()
        releaseContinuation = nil
    }
}
