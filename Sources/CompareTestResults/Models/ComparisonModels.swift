import Foundation

struct FolderSource: Identifiable, Hashable, Sendable {
    let id: UUID
    let url: URL

    init(id: UUID = UUID(), url: URL) {
        self.id = id
        self.url = Self.normalized(url)
    }

    static func normalized(_ url: URL) -> URL {
        url.resolvingSymlinksInPath().standardizedFileURL
    }

    static func fileSystemIdentity(for url: URL) -> String {
        let normalizedURL = normalized(url)
        if let values = try? normalizedURL.resourceValues(forKeys: [.fileResourceIdentifierKey]),
           let identifier = values.fileResourceIdentifier {
            return "resource:\(String(describing: identifier))"
        }
        return "path:\(normalizedURL.path)"
    }

    var name: String {
        url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
    }
}

struct FileVersion: Hashable, Sendable {
    let url: URL
    let fileSize: Int64
    let modificationDate: Date?

    var loadIdentity: String {
        let timestamp = modificationDate?.timeIntervalSince1970 ?? 0
        return "\(url.path)|\(fileSize)|\(timestamp)"
    }
}

struct ComparedFile: Identifiable, Hashable, Sendable {
    let relativePath: String
    let name: String
    let versions: [UUID: FileVersion]

    var id: String { relativePath }
}

struct FolderScanError: Hashable, Sendable {
    let folderID: UUID
    let message: String
}

struct FolderScanResult: Sendable {
    let files: [ComparedFile]
    let errors: [FolderScanError]
}

enum PresentationMode: Equatable {
    case comparison
    case single
}

enum NavigationAction: Equatable {
    case previousFolder
    case nextFolder
    case previousFile
    case nextFile
    case exitSingle
}
