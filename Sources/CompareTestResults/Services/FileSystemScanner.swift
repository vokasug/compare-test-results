import Foundation

struct FileSystemScanner: Sendable {
    static let supportedExtensions: Set<String> = ["html", "htm", "svg", "png"]

    func scan(folders: [FolderSource]) -> FolderScanResult {
        var collected: [String: (name: String, versions: [UUID: FileVersion])] = [:]
        var errors: [FolderScanError] = []
        let manager = FileManager.default

        for folder in folders {
            var isDirectory: ObjCBool = false
            guard manager.fileExists(atPath: folder.url.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                errors.append(FolderScanError(
                    folderID: folder.id,
                    message: "Папка недоступна: \(folder.url.path)"
                ))
                continue
            }

            var enumerationError: String?
            guard let enumerator = manager.enumerator(
                at: folder.url,
                includingPropertiesForKeys: [
                    .isRegularFileKey,
                    .fileSizeKey,
                    .contentModificationDateKey
                ],
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { url, error in
                    enumerationError = "\(url.lastPathComponent): \(error.localizedDescription)"
                    return true
                }
            ) else {
                errors.append(FolderScanError(
                    folderID: folder.id,
                    message: "Не удалось прочитать папку: \(folder.url.path)"
                ))
                continue
            }

            let rootComponents = folder.url.pathComponents
            for case let fileURL as URL in enumerator {
                guard Self.supportedExtensions.contains(fileURL.pathExtension.lowercased()) else {
                    continue
                }

                do {
                    let values = try fileURL.resourceValues(forKeys: [
                        .isRegularFileKey,
                        .fileSizeKey,
                        .contentModificationDateKey
                    ])
                    guard values.isRegularFile == true else { continue }

                    let components = fileURL.standardizedFileURL.pathComponents
                    guard components.count > rootComponents.count,
                          Array(components.prefix(rootComponents.count)) == rootComponents else {
                        continue
                    }
                    let relativePath = components.dropFirst(rootComponents.count).joined(separator: "/")
                    guard !relativePath.isEmpty else { continue }

                    let version = FileVersion(
                        url: fileURL.standardizedFileURL,
                        fileSize: Int64(values.fileSize ?? 0),
                        modificationDate: values.contentModificationDate
                    )
                    if var existing = collected[relativePath] {
                        existing.versions[folder.id] = version
                        collected[relativePath] = existing
                    } else {
                        collected[relativePath] = (
                            name: fileURL.lastPathComponent,
                            versions: [folder.id: version]
                        )
                    }
                } catch {
                    enumerationError = "\(fileURL.lastPathComponent): \(error.localizedDescription)"
                }
            }

            if let enumerationError {
                errors.append(FolderScanError(folderID: folder.id, message: enumerationError))
            }
        }

        let files = collected.map { relativePath, value in
            ComparedFile(
                relativePath: relativePath,
                name: value.name,
                versions: value.versions
            )
        }.sorted { lhs, rhs in
            let order = lhs.relativePath.localizedStandardCompare(rhs.relativePath)
            return order == .orderedSame
                ? lhs.relativePath < rhs.relativePath
                : order == .orderedAscending
        }

        return FolderScanResult(files: files, errors: errors)
    }
}
