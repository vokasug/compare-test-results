import Foundation

struct FolderPersistence {
    private let defaults: UserDefaults
    private let pathsKey: String

    init(defaults: UserDefaults = .standard, pathsKey: String = "compare-test-results.folderPaths") {
        self.defaults = defaults
        self.pathsKey = pathsKey
    }

    func loadURLs() -> [URL]? {
        guard defaults.object(forKey: pathsKey) != nil else { return nil }
        return (defaults.stringArray(forKey: pathsKey) ?? []).map {
            URL(fileURLWithPath: $0, isDirectory: true).standardizedFileURL
        }
    }

    func save(folders: [FolderSource]) {
        defaults.set(folders.map(\.url.path), forKey: pathsKey)
    }
}
