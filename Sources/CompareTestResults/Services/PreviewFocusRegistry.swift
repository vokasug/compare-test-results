import AppKit
import WebKit

@MainActor
final class PreviewFocusRegistry {
    private final class WeakPreview {
        weak var view: WKWebView?

        init(_ view: WKWebView) {
            self.view = view
        }
    }

    private var views: [UUID: WeakPreview] = [:]

    func register(_ view: WKWebView, for folderID: UUID) {
        views[folderID] = WeakPreview(view)
    }

    func unregister(_ view: WKWebView, for folderID: UUID) {
        guard views[folderID]?.view === view else { return }
        views[folderID] = nil
    }

    @discardableResult
    func focus(_ folderID: UUID) -> Bool {
        guard let view = views[folderID]?.view, let window = view.window else { return false }
        return window.makeFirstResponder(view)
    }
}
