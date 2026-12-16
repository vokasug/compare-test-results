import SwiftUI

struct FileSidebar: View {
    @EnvironmentObject private var store: ComparisonStore

    var body: some View {
        Group {
            if store.files.isEmpty {
                ContentUnavailableView(
                    "Нет поддерживаемых файлов",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("Добавьте папки с HTML, SVG или PNG.")
                )
            } else if store.visibleFiles.isEmpty {
                ContentUnavailableView(
                    "Ничего не найдено",
                    systemImage: "magnifyingglass",
                    description: Text("Измените поисковый запрос.")
                )
            } else {
                List(selection: selection) {
                    Section {
                        ForEach(store.visibleFiles) { file in
                            FileRow(file: file, folderCount: store.folders.count)
                                .tag(file.id)
                        }
                    } header: {
                        Text("\(store.files.count) \(RussianPlurals.files(store.files.count)) · \(store.folders.count) \(RussianPlurals.folders(store.folders.count))")
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .searchable(text: $store.searchText, placement: .sidebar, prompt: "Имя или путь")
        .navigationSplitViewColumnWidth(min: 220, ideal: 265, max: 350)
    }

    private var selection: Binding<String?> {
        Binding(
            get: { store.selectedFileID },
            set: { newValue in
                if let newValue {
                    store.select(fileID: newValue)
                }
            }
        )
    }
}

private struct FileRow: View {
    let file: ComparedFile
    let folderCount: Int

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: isImage ? "photo" : "doc.richtext")
                .foregroundStyle(Color.accentColor)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if file.relativePath != file.name {
                    Text(file.relativePath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else {
                    Text(file.name.pathExtension.uppercased())
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            Text("\(file.versions.count)/\(folderCount)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(file.versions.count == folderCount ? Color.secondary : Color.orange)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.quaternary, in: Capsule())
                .help(file.versions.count == folderCount
                      ? "Файл есть во всех папках"
                      : "Файл есть не во всех папках")
        }
        .padding(.vertical, 3)
        .help(file.relativePath)
    }

    private var isImage: Bool {
        let name = file.name.lowercased()
        return name.hasSuffix(".svg") || name.hasSuffix(".png")
    }
}

private extension String {
    var pathExtension: String {
        URL(fileURLWithPath: self).pathExtension
    }
}
