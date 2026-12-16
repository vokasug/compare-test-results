import WebKit

enum SVGPreviewFitter {
    static func fitIfNeeded(in webView: WKWebView) {
        guard webView.url?.pathExtension.lowercased() == "svg" else { return }
        webView.evaluateJavaScript(javaScript, completionHandler: nil)
    }

    static let javaScript = """
    (() => {
        const svg = document.documentElement;
        if (!(svg instanceof SVGSVGElement)) return;

        // A viewBox is required for the contents to scale with the viewport.
        // Preserve the original coordinate system for SVGs with only width/height.
        if (!svg.hasAttribute('viewBox')) {
            const width = svg.width.baseVal.value;
            const height = svg.height.baseVal.value;
            if (width > 0 && height > 0) {
                svg.setAttribute('viewBox', `0 0 ${width} ${height}`);
            }
        }

        svg.setAttribute('width', '100%');
        svg.setAttribute('height', '100%');
        svg.setAttribute('preserveAspectRatio', 'xMidYMid meet');

        const styles = {
            'box-sizing': 'border-box',
            'display': 'block',
            'position': 'fixed',
            'inset': '0',
            'margin': '0',
            'padding': '0',
            'width': '100vw',
            'height': '100vh',
            'min-width': '0',
            'min-height': '0',
            'max-width': '100vw',
            'max-height': '100vh',
            'overflow': 'hidden'
        };
        for (const [property, value] of Object.entries(styles)) {
            svg.style.setProperty(property, value, 'important');
        }
    })();
    """
}
