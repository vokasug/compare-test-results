import Foundation
import Testing
import WebKit
@testable import CompareTestResults

@Suite
@MainActor
struct SVGPreviewTests {
    @Test
    func fitsWideSVGAndAdaptsToViewportResize() async throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="1200" height="600" viewBox="0 0 1200 600">
          <rect id="drawing" width="1200" height="600" fill="tomato"/>
        </svg>
        """
        let (webView, root) = try await load(svg: svg, viewport: CGSize(width: 300, height: 400))
        defer { try? FileManager.default.removeItem(at: root) }

        try await webView.evaluateJavaScript(SVGPreviewFitter.javaScript)
        var rect = try await drawingRect(in: webView)
        assertContained(rect, in: CGSize(width: 300, height: 400))
        #expect(abs(rect[1] - 125) < 0.5)
        #expect(abs((rect[2] - rect[0]) - 300) < 0.5)
        #expect(abs((rect[3] - rect[1]) - 150) < 0.5)

        webView.frame.size = CGSize(width: 700, height: 350)
        rect = try await drawingRect(in: webView)
        assertContained(rect, in: CGSize(width: 700, height: 350))
        #expect(abs(rect[0]) < 0.5)
        #expect(abs(rect[1]) < 0.5)
        #expect(abs((rect[2] - rect[0]) - 700) < 0.5)
        #expect(abs((rect[3] - rect[1]) - 350) < 0.5)
    }

    @Test
    func fitsTallSVGWithoutViewBox() async throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="600" height="1200">
          <rect id="drawing" width="600" height="1200" fill="royalblue"/>
        </svg>
        """
        let (webView, root) = try await load(svg: svg, viewport: CGSize(width: 300, height: 300))
        defer { try? FileManager.default.removeItem(at: root) }

        try await webView.evaluateJavaScript(SVGPreviewFitter.javaScript)
        let rect = try await drawingRect(in: webView)
        assertContained(rect, in: CGSize(width: 300, height: 300))
        #expect(abs(rect[0] - 75) < 0.5)
        #expect(abs((rect[2] - rect[0]) - 150) < 0.5)
        #expect(abs((rect[3] - rect[1]) - 300) < 0.5)

        let viewBox = try await webView.evaluateJavaScript("document.documentElement.getAttribute('viewBox')")
        #expect(viewBox as? String == "0 0 600 1200")
    }

    private func load(svg: String, viewport: CGSize) async throws -> (WKWebView, URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("SVGPreviewTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let url = root.appendingPathComponent("image.svg")
        try Data(svg.utf8).write(to: url)

        let webView = WKWebView(frame: CGRect(origin: .zero, size: viewport))
        let loader = NavigationLoader()
        webView.navigationDelegate = loader
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                loader.continuation = continuation
                webView.loadFileURL(url, allowingReadAccessTo: root)
            }
            withExtendedLifetime(loader) {}
            return (webView, root)
        } catch {
            try? FileManager.default.removeItem(at: root)
            throw error
        }
    }

    private func drawingRect(in webView: WKWebView) async throws -> [Double] {
        let result = try await webView.evaluateJavaScript("""
        (() => {
            const rect = document.getElementById('drawing').getBoundingClientRect();
            return [rect.left, rect.top, rect.right, rect.bottom, innerWidth, innerHeight];
        })();
        """)
        let values = try #require(result as? [Any])
        try #require(values.count == 6)
        return try values.map { value in
            let number = try #require(value as? NSNumber)
            return number.doubleValue
        }
    }

    private func assertContained(_ rect: [Double], in viewport: CGSize) {
        #expect(abs(rect[4] - viewport.width) < 0.5)
        #expect(abs(rect[5] - viewport.height) < 0.5)
        #expect(rect[0] >= -0.5)
        #expect(rect[1] >= -0.5)
        #expect(rect[2] <= viewport.width + 0.5)
        #expect(rect[3] <= viewport.height + 0.5)
    }
}

@MainActor
private final class NavigationLoader: NSObject, WKNavigationDelegate {
    var continuation: CheckedContinuation<Void, Error>?

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        continuation?.resume()
        continuation = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}
