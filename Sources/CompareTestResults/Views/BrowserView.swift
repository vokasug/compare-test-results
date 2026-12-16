import SwiftUI
import WebKit

final class PreviewWebView: WKWebView {
    var onActivate: (() -> Void)?
    var previewFolderID: UUID?
    var loadedDocumentIdentity: String?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        onActivate?()
        super.mouseDown(with: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        onActivate?()
        super.rightMouseDown(with: event)
    }

    override func otherMouseDown(with event: NSEvent) {
        onActivate?()
        super.otherMouseDown(with: event)
    }
}

struct BrowserView: NSViewRepresentable {
    let version: FileVersion
    let folder: FolderSource
    let reloadToken: Int
    let focusRegistry: PreviewFocusRegistry
    let onSelect: () -> Void
    let onLoading: (Bool) -> Void
    let onError: (String?) -> Void

    final class Coordinator: NSObject, WKNavigationDelegate {
        var onLoading: (Bool) -> Void
        var onError: (String?) -> Void

        init(onLoading: @escaping (Bool) -> Void, onError: @escaping (String?) -> Void) {
            self.onLoading = onLoading
            self.onError = onError
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onError(nil)
            onLoading(true)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onLoading(false)
            onError(nil)
            SVGPreviewFitter.fitIfNeeded(in: webView)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            report(error)
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            report(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            onLoading(false)
            onError("Процесс отображения WebKit завершился. Перезагрузите эту версию через ⌘R.")
        }

        private func report(_ error: Error) {
            let nsError = error as NSError
            guard nsError.code != NSURLErrorCancelled else { return }
            onLoading(false)
            onError(error.localizedDescription)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onLoading: onLoading, onError: onError)
    }

    func makeNSView(context: Context) -> PreviewWebView {
        let configuration = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = preferences

        let webView = PreviewWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsMagnification = true
        webView.allowsBackForwardNavigationGestures = true
        webView.onActivate = onSelect
        webView.previewFolderID = folder.id
        #if DEBUG
        webView.isInspectable = true
        #endif
        focusRegistry.register(webView, for: folder.id)
        loadIfNeeded(webView)
        return webView
    }

    func updateNSView(_ webView: PreviewWebView, context: Context) {
        webView.onActivate = onSelect
        webView.previewFolderID = folder.id
        context.coordinator.onLoading = onLoading
        context.coordinator.onError = onError
        focusRegistry.register(webView, for: folder.id)
        loadIfNeeded(webView)
    }

    static func dismantleNSView(_ webView: PreviewWebView, coordinator: Coordinator) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.onActivate = nil
    }

    private func loadIfNeeded(_ webView: PreviewWebView) {
        let identity = "\(folder.id.uuidString)|\(version.loadIdentity)|\(reloadToken)"
        guard webView.loadedDocumentIdentity != identity else { return }
        webView.loadedDocumentIdentity = identity
        if webView.loadFileURL(version.url, allowingReadAccessTo: folder.url) == nil {
            onLoading(false)
            onError("WebKit не смог открыть файл \(version.url.lastPathComponent).")
        }
    }
}
