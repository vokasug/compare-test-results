import AppKit

@MainActor
enum FolderPicker {
    static func choose(allowsMultiple: Bool) async -> [URL] {
        await withCheckedContinuation { continuation in
            let panel = NSOpenPanel()
            panel.title = allowsMultiple ? "Выберите 2–4 папки" : "Добавить папку"
            panel.message = allowsMultiple
                ? "Одинаковые файлы будут сопоставлены по относительным путям."
                : "Папка будет добавлена справа от текущих версий."
            panel.prompt = "Выбрать"
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = false
            panel.allowsMultipleSelection = allowsMultiple
            panel.resolvesAliases = true
            panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
            panel.begin { response in
                continuation.resume(returning: response == .OK ? panel.urls : [])
            }
        }
    }
}
