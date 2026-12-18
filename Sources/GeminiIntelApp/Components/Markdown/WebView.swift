import SwiftUI
import WebKit

@MainActor
final class GeminiBrowser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    static let home = URL(string: "https://gemini.google.com/app")!
    let web = WKWebView()
    @Published var loading = false
    @Published var failure: String?
    @Published var host = ""
    @Published var canBack = false
    private var observations: [NSKeyValueObservation] = []
    private var requested: AppRoute?

    override init() {
        super.init()
        web.navigationDelegate = self
        web.uiDelegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(runCheck),
            name: Self.localCheck, object: nil)
        web.allowsBackForwardNavigationGestures = true
        observations = [
            web.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in
                Task { @MainActor in self?.syncNavigation() }
            },
            web.observe(\.url, options: [.new]) { [weak self] _, _ in
                Task { @MainActor in self?.syncNavigation() }
            }
        ]
        NotificationCenter.default.addObserver(self, selector: #selector(resumeIfStale),
            name: NSWindow.didBecomeKeyNotification, object: nil)
    }

    static let localCheck = Notification.Name("GeminiIntel.LocalCheck")

    @objc private func runCheck(_ event: Notification) {
        guard let window = event.object as? NSWindow, window === web.window,
              let file = Bundle.main.url(forResource: "LocalCheck", withExtension: "html") else { return }
        failure = nil
        web.loadFileURL(file, allowingReadAccessTo: file)
    }

    private func syncNavigation() {
        host = web.url?.host ?? ""
        canBack = web.canGoBack
    }

    @objc private func resumeIfStale(_ event: Notification) {
        guard let window = event.object as? NSWindow, window === web.window,
              let url = web.url, url.host == "accounts.google.com",
              url.path.hasSuffix("/error"), !web.isLoading else { return }
        load()
    }

    func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.shouldPerformDownload ? .download : .allow)
    }
    func webView(_ view: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
        let attachment = disposition?.lowercased().hasPrefix("attachment") == true
        decisionHandler(attachment || !response.canShowMIMEType ? .download : .allow)
    }
    func webView(_ view: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }
    func webView(_ view: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        guard let window = web.window else { completionHandler(nil); return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (suggestedFilename as NSString).lastPathComponent
        panel.beginSheetModal(for: window) { result in
            completionHandler(result == .OK ? panel.url : nil)
        }
    }
    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        guard (error as NSError).code != NSURLErrorCancelled, let window = web.window else { return }
        NSAlert(error: error).beginSheetModal(for: window)

    }

    func update(_ route: AppRoute) {
        if route != requested { load(route) }
    }

    func load(_ route: AppRoute = .home) {
        requested = route
        failure = nil
        web.load(URLRequest(url: route == .home ? Self.home : route.url, timeoutInterval: 30))
    }

    func reload() {
        if failure != nil || web.url == nil { load() } else { web.reload() }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true
    }
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        host = webView.url?.host ?? ""
        canBack = webView.canGoBack
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        canBack = webView.canGoBack
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }
    private func failed(_ error: Error) {
        let issue = error as NSError
        if issue.code == NSURLErrorCancelled || (issue.domain == "WebKitErrorDomain" && issue.code == 102) {
            loading = web.isLoading
            return
        }
        loading = false
        failure = "Gemini couldn’t load. " + error.localizedDescription
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loading = false
        failure = "The web page stopped responding. Please try again."
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil, let url = action.request.url, url.scheme == "https" {
            NSWorkspace.shared.open(url)
        }
        return nil
    }
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.begin { result in completionHandler(result == .OK ? panel.urls : nil) }
    }
}

struct WebView: NSViewRepresentable {
    let browser: GeminiBrowser
    let route: AppRoute
    func makeNSView(context: Context) -> WKWebView { browser.web }
    func updateNSView(_ view: WKWebView, context: Context) { browser.update(route) }
}
