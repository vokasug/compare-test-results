import SwiftUI

struct FolderBadge: View {
    let index: Int
    var size: CGFloat = 25

    var body: some View {
        Text(FolderPalette.letter(at: index))
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(FolderUIColor.color(at: index), in: RoundedRectangle(cornerRadius: size * 0.28))
            .accessibilityLabel("Папка \(FolderPalette.letter(at: index))")
    }
}

enum FolderUIColor {
    static func color(at index: Int) -> Color {
        switch index {
        case 0: .blue
        case 1: .purple
        case 2: .orange
        case 3: .green
        default: .gray
        }
    }
}

struct PreviewPane: View {
    let file: ComparedFile
    let folder: FolderSource
    let folderIndex: Int
    let folderCount: Int
    let version: FileVersion?
    let isSelected: Bool
    let isSingle: Bool
    let reloadToken: Int
    let focusRegistry: PreviewFocusRegistry
    let onSelect: () -> Void
    let onToggleSingleMode: () -> Void
    let onReload: () -> Void
    let onPreviousVersion: () -> Void
    let onNextVersion: () -> Void

    @State private var isLoading = false
    @State private var loadError: String?

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(
                    isSelected ? Color.accentColor : Color(nsColor: .separatorColor),
                    lineWidth: isSelected ? 2 : 0.7
                )
        }
        .accessibilityLabel("\(file.relativePath), папка \(folder.name)")
    }

    private var header: some View {
        HStack(spacing: 9) {
            FolderBadge(index: folderIndex, size: isSingle ? 29 : 25)
            VStack(alignment: .leading, spacing: 3) {
                Text(isSingle ? file.relativePath : file.name)
                    .font(isSingle ? .headline : .subheadline.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(isSingle ? folder.url.path : folder.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 4)
            if isSingle {
                Text("\(folderIndex + 1) из \(folderCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button(action: onPreviousVersion) {
                    Image(systemName: "chevron.left")
                }
                .disabled(folderIndex == 0)
                .help("Предыдущая папка (←)")
                Button(action: onNextVersion) {
                    Image(systemName: "chevron.right")
                }
                .disabled(folderIndex == folderCount - 1)
                .help("Следующая папка (→)")
            }
        }
        .padding(.horizontal, isSingle ? 14 : 10)
        .frame(height: isSingle ? 64 : 57)
        .contentShape(Rectangle())
        .gesture(
            TapGesture(count: 2)
                .onEnded { onToggleSingleMode() }
        )
        .simultaneousGesture(
            TapGesture(count: 1)
                .onEnded { onSelect() }
        )
        .help(headerHelp)
    }

    private var headerHelp: String {
        let path = version?.url.path ?? "\(file.relativePath)\n\(folder.url.path)"
        let hint = isSingle
            ? "Двойной клик — показать все версии"
            : "Двойной клик — развернуть на всю область"
        return "\(path)\n\(hint)"
    }

    @ViewBuilder
    private var content: some View {
        if let version {
            ZStack {
                BrowserView(
                    version: version,
                    folder: folder,
                    reloadToken: reloadToken,
                    focusRegistry: focusRegistry,
                    onSelect: onSelect,
                    onLoading: { isLoading = $0 },
                    onError: { loadError = $0 }
                )

                if isLoading && loadError == nil {
                    VStack {
                        HStack {
                            Spacer()
                            ProgressView()
                                .controlSize(.small)
                                .padding(8)
                                .background(.regularMaterial, in: Capsule())
                        }
                        Spacer()
                    }
                    .padding(8)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }

                if let loadError {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("Не удалось загрузить файл")
                            .font(.headline)
                        Text(loadError)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(4)
                        Button("Перезагрузить", action: onReload)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(nsColor: .controlBackgroundColor))
                }
            }
        } else {
            ContentUnavailableView {
                Label("Файл отсутствует", systemImage: "doc")
            } description: {
                Text("Папка \(FolderPalette.letter(at: folderIndex)) · \(folder.name)")
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .controlBackgroundColor))
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)
        }
    }
}
