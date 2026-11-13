import AppKit
import SwiftUI
import WebKit

/// Displays the source-controlled HTML footer bundled with the app, directly on the Settings window background.
struct SettingsFooterContentView: NSViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.underPageBackgroundColor = .clear
        configureScrollViews(in: webView)

        if let url = Bundle.main.url(forResource: "SettingsFooter", withExtension: "html", subdirectory: "Settings") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            webView.loadHTMLString(Self.developmentFallback, baseURL: nil)
        }
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        configureScrollViews(in: webView)
    }

    private func configureScrollViews(in view: NSView) {
        if let scrollView = view as? NSScrollView {
            scrollView.drawsBackground = false
            scrollView.hasVerticalScroller = false
            scrollView.hasHorizontalScroller = false
        }
        view.subviews.forEach { configureScrollViews(in: $0) }
    }

    private static let developmentFallback = """
    <!doctype html><html><body style="margin:0;background:transparent;color:GrayText;font:12px -apple-system">Dock Mini</body></html>
    """

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            decisionHandler(navigationAction.navigationType == .other ? .allow : .cancel)
        }
    }
}
