import SwiftUI

struct FolderManagementView: View {
    @EnvironmentObject private var store: ComparisonStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Папки для сравнения")
                    .font(.title2.weight(.semibold))
                Text("Порядок в списке определяет порядок колонок и обозначения A–D.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)

            Divider()

            if store.folders.isEmpty {
                ContentUnavailableView(
                    "Папки не выбраны",
                    systemImage: "folder.badge.plus",
                    description: Text("Добавьте хотя бы одну папку с HTML, SVG или PNG.")
                )
            } else {
                List {
                    ForEach(Array(store.folders.enumerated()), id: \.element.id) { index, folder in
                        HStack(spacing: 12) {
                            FolderBadge(index: index, size: 29)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(folder.name)
                                    .font(.body.weight(.medium))
                                Text(folder.url.path)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .textSelection(.enabled)
                            }
                            Spacer(minLength: 8)
                            Button { store.moveFolder(id: folder.id, by: -1) } label: {
                                Image(systemName: "chevron.up")
                            }
                            .disabled(index == 0)
                            .help("Переместить влево")
                            Button { store.moveFolder(id: folder.id, by: 1) } label: {
                                Image(systemName: "chevron.down")
                            }
                            .disabled(index == store.folders.count - 1)
                            .help("Переместить вправо")
                            Button(role: .destructive) {
                                Task { await store.removeFolder(id: folder.id) }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .help("Удалить из сравнения (файлы не удаляются)")
                        }
                        .padding(.vertical, 5)
                    }
                }
                .listStyle(.inset)
            }

            Divider()

            HStack {
                Text("\(store.folders.count) из \(ComparisonStore.folderLimit)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Выбрать заново…") { store.chooseFolders(replacing: true) }
                Button("Добавить…") { store.chooseFolders(replacing: false) }
                    .disabled(store.folders.count >= ComparisonStore.folderLimit)
                Button("Готово") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(minWidth: 680, idealWidth: 720, minHeight: 390, idealHeight: 440)
        .alert("Compare test results", isPresented: alertIsPresented) {
            Button("OK") { store.alertMessage = nil }
        } message: {
            Text(store.alertMessage ?? "")
        }
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { store.alertMessage != nil },
            set: { if !$0 { store.alertMessage = nil } }
        )
    }
}

struct KeyboardHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 12) {
                Image(systemName: "keyboard")
                    .font(.system(size: 34))
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Быстрое сравнение")
                        .font(.title2.weight(.semibold))
                    Text("Клик по документу выбирает его версию.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 13) {
                section("В любой раскладке")
                row("←  /  →", "Предыдущая / следующая папка")
                row("↑  /  ↓", "Предыдущий / следующий файл")
                row("⌘↩", "Один файл / все версии")
                row("Esc", "Выйти из одиночного режима")
                row("Двойной клик", "По заголовку карточки — развернуть / вернуть все")
                Divider().gridCellColumns(2)
                section("Файлы и папки")
                row("⌘R", "Перезагрузить выбранную версию")
                row("⇧⌘R", "Перезагрузить всё и сканировать")
                row("⌘O", "Выбрать набор из 2–4 папок")
                row("⇧⌘O", "Добавить папку")
            }

            Text("На границах списка переход останавливается. При активном поиске стрелки вверх и вниз работают по отфильтрованным файлам.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Spacer()
                Button("Готово") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    private func section(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .gridCellColumns(2)
    }

    private func row(_ key: String, _ description: String) -> some View {
        GridRow {
            Text(key)
                .font(.body.monospaced().weight(.medium))
                .frame(minWidth: 80, alignment: .trailing)
            Text(description)
        }
    }
}
