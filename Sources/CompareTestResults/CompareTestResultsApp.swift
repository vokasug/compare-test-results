import SwiftUI

@main
struct CompareTestResultsApp: App {
    @StateObject private var store = ComparisonStore()

    var body: some Scene {
        WindowGroup("Compare test results") {
            RootView()
                .environmentObject(store)
        }
        .defaultSize(width: 1520, height: 960)
        .defaultPosition(.center)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Выбрать папки…") { store.chooseFolders(replacing: true) }
                    .keyboardShortcut("o", modifiers: .command)
                Button("Добавить папку…") { store.chooseFolders(replacing: false) }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                    .disabled(store.folders.count >= ComparisonStore.folderLimit)
                Divider()
                Button("Перезагрузить выбранную версию") { store.reloadSelected() }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(store.selectedVersion == nil)
                Button("Перезагрузить всё") { store.reloadAll() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                    .disabled(store.folders.isEmpty)
            }

            CommandGroup(after: .sidebar) {
                Button(store.isSingle ? "Показать все версии" : "Один файл") {
                    store.toggleSingleMode()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!store.isSingle && store.selectedFile == nil)
            }

            CommandGroup(replacing: .help) {
                Button("Горячие клавиши Compare test results") { store.isHelpPresented = true }
            }
        }
    }
}
