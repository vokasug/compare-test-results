import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: ComparisonStore
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var keyboardMonitor: KeyboardMonitor?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            FileSidebar()
        } detail: {
            ComparisonView()
        }
        .navigationTitle(store.selectedFile?.name ?? "Compare test results")
        .frame(minWidth: 900, minHeight: 560)
        .toolbar { toolbarContent }
        .sheet(isPresented: $store.isFolderManagementPresented) {
            FolderManagementView()
        }
        .sheet(isPresented: $store.isHelpPresented) {
            KeyboardHelpView()
        }
        .alert("Compare test results", isPresented: alertIsPresented) {
            Button("OK") { store.alertMessage = nil }
        } message: {
            Text(store.alertMessage ?? "")
        }
        .task {
            await store.rescan()
        }
        .onAppear {
            let monitor = KeyboardMonitor(
                actionHandler: { store.perform($0) },
                isEnabled: { !store.isFolderManagementPresented && !store.isHelpPresented },
                isSingle: { store.isSingle }
            )
            keyboardMonitor = monitor
            monitor.start()
        }
        .onDisappear {
            keyboardMonitor?.stop()
            keyboardMonitor = nil
        }
        .onChange(of: store.mode) { _, newMode in
            let update = {
                columnVisibility = newMode == .single ? .detailOnly : .all
            }
            if reduceMotion {
                update()
            } else {
                withAnimation(.easeInOut(duration: 0.2), update)
            }
        }
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { store.alertMessage != nil },
            set: { isPresented in
                if !isPresented { store.alertMessage = nil }
            }
        )
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("Выбрать 2–4 папки…") { store.chooseFolders(replacing: true) }
                Button("Добавить папку…") { store.chooseFolders(replacing: false) }
                    .disabled(store.folders.count >= ComparisonStore.folderLimit)
                Divider()
                Button("Управление папками…") { store.isFolderManagementPresented = true }
            } label: {
                Label("Папки", systemImage: "folder.badge.gearshape")
            }
            .help("Выбрать и упорядочить папки")
        }

        ToolbarItemGroup(placement: .primaryAction) {
            if store.isScanning {
                ProgressView()
                    .controlSize(.small)
                    .help("Сканирование папок")
            }

            Button { store.reloadSelected() } label: {
                Image(systemName: "arrow.clockwise")
            }
            .disabled(store.selectedVersion == nil)
            .help("Перезагрузить выбранную версию (⌘R)")
            .accessibilityLabel("Перезагрузить выбранную версию")

            Button { store.openSelectedExternally() } label: {
                Image(systemName: "safari")
            }
            .disabled(store.selectedVersion == nil)
            .help("Открыть выбранную версию в браузере")
            .accessibilityLabel("Открыть в браузере")

            Button { store.revealSelectedInFinder() } label: {
                Image(systemName: "folder")
            }
            .disabled(store.selectedVersion == nil)
            .help("Показать выбранный файл в Finder")
            .accessibilityLabel("Показать в Finder")

            Button { store.toggleSingleMode() } label: {
                Image(systemName: store.isSingle ? "rectangle.split.2x1" : "rectangle.inset.filled")
            }
            .disabled(!store.isSingle && store.selectedFile == nil)
            .help(store.isSingle ? "Показать все версии (⌘↩ или Esc)" : "Один файл на всю область (⌘↩)")
            .accessibilityLabel(store.isSingle ? "Показать все версии" : "Один файл")

            Button { store.isHelpPresented = true } label: {
                Image(systemName: "questionmark.circle")
            }
            .help("Горячие клавиши")
            .accessibilityLabel("Горячие клавиши")
        }
    }
}
