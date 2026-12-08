import AppKit
import SwiftUI
import WebKit

/// Embeds oa.zalo.me using a standard persistent WKWebsiteDataStore without DOM injection.
struct OAWebView: NSViewRepresentable {
    @ObservedObject var model: OAWorkspaceModel

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Safari/605.1.15"
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        context.coordinator.bind(webView: webView)
        webView.load(URLRequest(url: model.startPage.url))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // Navigation actions are driven imperatively via Coordinator closures.
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let model: OAWorkspaceModel
        private weak var webView: WKWebView?
        private var observations: [NSKeyValueObservation] = []

        init(model: OAWorkspaceModel) {
            self.model = model
        }

        func bind(webView: WKWebView) {
            self.webView = webView

            model.webViewReloadRequested = { [weak webView] in
                webView?.reload()
            }
            model.webViewBackRequested = { [weak webView] in
                if webView?.canGoBack == true { webView?.goBack() }
            }
            model.webViewForwardRequested = { [weak webView] in
                if webView?.canGoForward == true { webView?.goForward() }
            }
            model.webViewNavigateRequested = { [weak webView] url in
                webView?.load(URLRequest(url: url))
            }

            observations = [
                webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                    Task { @MainActor in
                        self?.model.loadingProgress = view.estimatedProgress
                    }
                },
                webView.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
                    Task { @MainActor in
                        self?.model.isLoadingWeb = view.isLoading
                        self?.model.canGoBack = view.canGoBack
                        self?.model.canGoForward = view.canGoForward
                    }
                },
                webView.observe(\.url, options: [.new]) { [weak self] view, _ in
                    Task { @MainActor in
                        if let abs = view.url?.absoluteString {
                            self?.model.currentURLString = abs
                        }
                    }
                },
                webView.observe(\.title, options: [.new]) { [weak self] view, _ in
                    Task { @MainActor in
                        if let title = view.title, !title.isEmpty {
                            self?.model.pageTitle = title
                        }
                    }
                },
            ]
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let nsErr = error as NSError
            if nsErr.code == NSURLErrorCancelled { return }
            model.webErrorMessage = error.localizedDescription
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.webErrorMessage = nil
            model.canGoBack = webView.canGoBack
            model.canGoForward = webView.canGoForward
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let host = (url.host ?? "").lowercased()
            let allowedInApp = host.hasSuffix("zalo.me")
                || host.hasSuffix("zaloapp.com")
                || host.hasSuffix("zing.vn")
                || host == "accounts.google.com"
                || url.scheme == "about"
            if !allowedInApp && (url.scheme == "https" || url.scheme == "http") {
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url {
                let host = (url.host ?? "").lowercased()
                if host.hasSuffix("zalo.me") || host.hasSuffix("zaloapp.com") {
                    webView.load(URLRequest(url: url))
                } else {
                    NSWorkspace.shared.open(url)
                }
            }
            return nil
        }

        func webView(
            _ webView: WKWebView,
            runOpenPanelWith parameters: WKOpenPanelParameters,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping ([URL]?) -> Void
        ) {
            let panel = NSOpenPanel()
            panel.allowsMultipleSelection = parameters.allowsMultipleSelection
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.title = "Chọn tệp hoặc ảnh gửi qua Zalo OA"
            if let dir = model.currentMediaFolderURL() {
                panel.directoryURL = dir
            }
            if let window = webView.window {
                panel.beginSheetModal(for: window) { response in
                    completionHandler(response == .OK ? panel.urls : nil)
                }
            } else {
                completionHandler(panel.runModal() == .OK ? panel.urls : nil)
            }
        }
    }
}
