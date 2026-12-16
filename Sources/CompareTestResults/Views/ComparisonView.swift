import SwiftUI

struct ComparisonView: View {
    @EnvironmentObject private var store: ComparisonStore

    var body: some View {
        VStack(spacing: 0) {
            mainContent
            if !store.folders.isEmpty {
                Divider()
                StatusBar()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private var mainContent: some View {
        if store.folders.isEmpty {
            welcome
        } else if store.files.isEmpty {
            emptyFiles
        } else if let file = store.selectedFile {
            previews(file)
        } else {
            ProgressView("Выбор файла…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var welcome: some View {
        ContentUnavailableView {
            Label("Сравнивайте без лишних окон", systemImage: "rectangle.split.2x1")
        } description: {
            Text("Выберите 2–4 папки. Compare test results сопоставит HTML, SVG и PNG по относительным путям и покажет версии рядом.")
                .frame(maxWidth: 460)
        } actions: {
            Button("Выбрать папки…") { store.chooseFolders(replacing: true) }
                .buttonStyle(.borderedProminent)
        }
    }

    private var emptyFiles: some View {
        ContentUnavailableView {
            Label(
                store.isScanning ? "Сканирование папок…" : "Поддерживаемых файлов нет",
                systemImage: store.isScanning ? "arrow.clockwise" : "doc.text.magnifyingglass"
            )
        } description: {
            if let message = store.scanErrors.first?.message {
                Text(message)
            } else {
                Text("Добавьте .html, .htm, .svg или .png в выбранные папки.")
            }
        } actions: {
            HStack {
                Button("Выбрать папки…") { store.chooseFolders(replacing: true) }
                Button("Сканировать снова") { store.scan() }
                    .disabled(store.isScanning)
            }
        }
    }

    @ViewBuilder
    private func previews(_ file: ComparedFile) -> some View {
        if store.isSingle, let folder = store.selectedFolder,
           let index = store.selectedFolderIndex {
            pane(file: file, folder: folder, index: index, isSingle: true)
                .padding(12)
        } else {
            HStack(spacing: 10) {
                ForEach(Array(store.folders.enumerated()), id: \.element.id) { index, folder in
                    pane(file: file, folder: folder, index: index, isSingle: false)
                }
            }
            .padding(10)
        }
    }

    private func pane(
        file: ComparedFile,
        folder: FolderSource,
        index: Int,
        isSingle: Bool
    ) -> some View {
        PreviewPane(
            file: file,
            folder: folder,
            folderIndex: index,
            folderCount: store.folders.count,
            version: file.versions[folder.id],
            isSelected: folder.id == store.selectedFolderID,
            isSingle: isSingle,
            reloadToken: store.reloadTokens[folder.id] ?? 0,
            focusRegistry: store.focusRegistry,
            onSelect: { store.select(folderID: folder.id) },
            onToggleSingleMode: { store.toggleSingleMode(for: folder.id) },
            onReload: {
                store.select(folderID: folder.id)
                store.reloadSelected()
            },
            onPreviousVersion: { store.moveHorizontal(-1) },
            onNextVersion: { store.moveHorizontal(1) }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct StatusBar: View {
    @EnvironmentObject private var store: ComparisonStore

    var body: some View {
        HStack(spacing: 8) {
            if let file = store.selectedFile, let folder = store.selectedFolder,
               let index = store.selectedFolderIndex {
                Circle()
                    .fill(FolderUIColor.color(at: index))
                    .frame(width: 7, height: 7)
                Text(file.relativePath)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("—")
                    .foregroundStyle(.tertiary)
                Text("Папка \(FolderPalette.letter(at: index)) · \(folder.name)")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(store.selectedVersion?.url.path ?? folder.url.path)
            }

            if !store.scanErrors.isEmpty {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(store.scanErrors.map(\.message).joined(separator: "\n"))
            }

            Spacer(minLength: 12)

            if store.folders.count == 1 {
                Text("Добавьте папку для сравнения")
                    .foregroundStyle(.orange)
            }

            Text(store.isSingle
                 ? "← → версии   ↑ ↓ файлы   Esc все версии"
                 : "← → папки   ↑ ↓ файлы   ⌘↩ один файл")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(.bar)
    }
}
