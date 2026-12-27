import AppKit
import SwiftUI

@MainActor
final class ComparisonStore: ObservableObject {
    static let folderLimit = 4

    @Published private(set) var folders: [FolderSource]
    @Published private(set) var files: [ComparedFile] = []
    @Published private(set) var selectedFileID: String?
    @Published private(set) var selectedFolderID: UUID?
    @Published private(set) var mode: PresentationMode = .comparison
    @Published private(set) var reloadTokens: [UUID: Int] = [:]
    @Published private(set) var scanErrors: [FolderScanError] = []
    @Published private(set) var isScanning = false
    @Published var searchText = ""
    @Published var isFolderManagementPresented = false
    @Published var isHelpPresented = false
    @Published var alertMessage: String?

    let focusRegistry = PreviewFocusRegistry()

    typealias ScanProvider = @Sendable ([FolderSource]) async -> FolderScanResult

    private let persistence: FolderPersistence?
    private let scanProvider: ScanProvider
    private var scanGeneration = 0

    init(
        initialFolders: [FolderSource]? = nil,
        persistence: FolderPersistence? = FolderPersistence(),
        scanProvider: ScanProvider? = nil
    ) {
        self.persistence = persistence
        self.scanProvider = scanProvider ?? { snapshot in
            await Task.detached(priority: .userInitiated) {
                FileSystemScanner().scan(folders: snapshot)
            }.value
        }
        let candidates: [FolderSource]
        if let initialFolders {
            candidates = initialFolders
        } else if let restored = persistence?.loadURLs() {
            candidates = restored.map { FolderSource(url: $0) }
        } else {
            // A fresh installation starts empty: folders must be chosen explicitly
            // and are never inferred from the build machine or bundled as samples.
            candidates = []
        }
        folders = Self.uniqueFolders(candidates)
        selectedFolderID = folders.first?.id
    }

    var isSingle: Bool { mode == .single }

    var visibleFiles: [ComparedFile] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return files }
        return files.filter { file in
            file.relativePath.localizedCaseInsensitiveContains(query)
                || file.name.localizedCaseInsensitiveContains(query)
        }
    }

    var selectedFile: ComparedFile? {
        guard let selectedFileID else { return nil }
        return files.first { $0.id == selectedFileID }
    }

    var selectedFolder: FolderSource? {
        guard let selectedFolderID else { return nil }
        return folders.first { $0.id == selectedFolderID }
    }

    var selectedFolderIndex: Int? {
        guard let selectedFolderID else { return nil }
        return folders.firstIndex { $0.id == selectedFolderID }
    }

    var selectedVersion: FileVersion? {
        guard let selectedFile, let selectedFolderID else { return nil }
        return selectedFile.versions[selectedFolderID]
    }

    func version(for folderID: UUID) -> FileVersion? {
        selectedFile?.versions[folderID]
    }

    func rescan() async {
        scanGeneration += 1
        let generation = scanGeneration
        let snapshot = folders
        let previousFileID = selectedFileID
        let previousFileIndex = files.firstIndex { $0.id == previousFileID }
        isScanning = true

        let result = await scanProvider(snapshot)

        guard generation == scanGeneration else { return }
        guard Set(snapshot) == Set(folders) else {
            isScanning = false
            return
        }
        files = result.files
        scanErrors = result.errors
        isScanning = false

        if let previousFileID, files.contains(where: { $0.id == previousFileID }) {
            selectedFileID = previousFileID
        } else if !files.isEmpty {
            let newIndex = min(previousFileIndex ?? 0, files.count - 1)
            selectedFileID = files[newIndex].id
        } else {
            selectedFileID = nil
        }

        if !folders.contains(where: { $0.id == selectedFolderID }) {
            selectedFolderID = folders.first?.id
        }
        if files.isEmpty || folders.isEmpty {
            mode = .comparison
        }
    }

    func scan() {
        Task { @MainActor [weak self] in
            await self?.rescan()
        }
    }

    func select(fileID: String) {
        guard files.contains(where: { $0.id == fileID }) else { return }
        selectedFileID = fileID
        if selectedFolderID == nil {
            selectedFolderID = folders.first?.id
        }
    }

    func select(folderID: UUID) {
        guard folders.contains(where: { $0.id == folderID }) else { return }
        selectedFolderID = folderID
        if selectedFileID == nil {
            selectedFileID = visibleFiles.first?.id
        }
    }

    func moveHorizontal(_ delta: Int) {
        let current = selectedFolderIndex
        guard let newIndex = ComparisonNavigator.movedIndex(
            current: current,
            delta: delta,
            count: folders.count
        ) else { return }
        selectedFolderID = folders[newIndex].id
        focusSelectedPreview()
    }

    func moveVertical(_ delta: Int) {
        let candidates = visibleFiles
        let current = candidates.firstIndex { $0.id == selectedFileID }
        guard let newIndex = ComparisonNavigator.movedIndex(
            current: current,
            delta: delta,
            count: candidates.count
        ) else { return }
        selectedFileID = candidates[newIndex].id
        if selectedFolderID == nil {
            selectedFolderID = folders.first?.id
        }
    }

    func perform(_ action: NavigationAction) {
        switch action {
        case .previousFolder:
            moveHorizontal(-1)
        case .nextFolder:
            moveHorizontal(1)
        case .previousFile:
            moveVertical(-1)
        case .nextFile:
            moveVertical(1)
        case .exitSingle:
            guard isSingle else { return }
            mode = .comparison
            focusSelectedPreview()
        }
    }

    func toggleSingleMode(for folderID: UUID? = nil) {
        if isSingle {
            mode = .comparison
            focusSelectedPreview()
            return
        }
        if let folderID {
            guard folders.contains(where: { $0.id == folderID }) else { return }
            selectedFolderID = folderID
        }
        guard selectedFile != nil, selectedFolder != nil else { return }
        mode = .single
        focusSelectedPreview()
    }

    func reloadSelected() {
        guard selectedVersion != nil, let selectedFolderID else { return }
        reloadTokens[selectedFolderID] = (reloadTokens[selectedFolderID] ?? 0) + 1
    }

    func reloadAll() {
        for folder in folders {
            reloadTokens[folder.id] = (reloadTokens[folder.id] ?? 0) + 1
        }
        scan()
    }

    @discardableResult
    func openSelectedExternally() -> Bool {
        guard let url = selectedVersion?.url else { return false }
        return NSWorkspace.shared.open(url)
    }

    func revealSelectedInFinder() {
        guard let url = selectedVersion?.url else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func chooseFolders(replacing: Bool) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let urls = await FolderPicker.choose(allowsMultiple: replacing)
            guard !urls.isEmpty else { return }
            let error: String?
            if replacing {
                error = await self.replaceFolders(with: urls)
            } else {
                error = await self.addFolder(url: urls[0])
            }
            if let error {
                self.alertMessage = error
            }
        }
    }

    @discardableResult
    func replaceFolders(with urls: [URL]) async -> String? {
        guard (2...Self.folderLimit).contains(urls.count) else {
            return "Выберите от 2 до 4 папок."
        }
        let normalized = urls.map(FolderSource.normalized)
        guard Set(normalized).count == normalized.count else {
            return "Одну и ту же папку нельзя добавить дважды."
        }
        if let error = validateDirectories(normalized) { return error }
        guard Set(normalized.map { FolderSource.fileSystemIdentity(for: $0) }).count == normalized.count else {
            return "Одну и ту же папку нельзя добавить дважды."
        }

        folders = normalized.map { FolderSource(url: $0) }
        selectedFolderID = folders.first?.id
        reloadTokens = [:]
        persistence?.save(folders: folders)
        await rescan()
        return nil
    }

    @discardableResult
    func addFolder(url: URL) async -> String? {
        guard folders.count < Self.folderLimit else {
            return "Можно сравнивать не более четырёх папок."
        }
        let normalized = FolderSource.normalized(url)
        guard !folders.contains(where: { $0.url == normalized }) else {
            return "Эта папка уже добавлена."
        }
        if let error = validateDirectories([normalized]) { return error }
        let identity = FolderSource.fileSystemIdentity(for: normalized)
        guard !folders.contains(where: { FolderSource.fileSystemIdentity(for: $0.url) == identity }) else {
            return "Эта папка уже добавлена."
        }

        let folder = FolderSource(url: normalized)
        folders.append(folder)
        if selectedFolderID == nil {
            selectedFolderID = folder.id
        }
        persistence?.save(folders: folders)
        await rescan()
        return nil
    }

    func removeFolder(id: UUID) async {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        folders.remove(at: index)
        reloadTokens[id] = nil
        if selectedFolderID == id {
            selectedFolderID = folders.isEmpty ? nil : folders[min(index, folders.count - 1)].id
        }
        persistence?.save(folders: folders)
        await rescan()
    }

    func moveFolder(id: UUID, by offset: Int) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        let destination = index + offset
        guard folders.indices.contains(destination) else { return }
        let folder = folders.remove(at: index)
        folders.insert(folder, at: destination)
        persistence?.save(folders: folders)
    }

    private static func uniqueFolders(_ candidates: [FolderSource]) -> [FolderSource] {
        var identities: Set<String> = []
        return candidates.filter { folder in
            identities.insert(FolderSource.fileSystemIdentity(for: folder.url)).inserted
        }
    }

    private func validateDirectories(_ urls: [URL]) -> String? {
        for url in urls {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                return "Папка недоступна: \(url.path)"
            }
        }
        return nil
    }

    private func focusSelectedPreview() {
        Task { @MainActor [weak self] in
            guard let self, let selectedFolderID else { return }
            self.focusRegistry.focus(selectedFolderID)
        }
    }
}
