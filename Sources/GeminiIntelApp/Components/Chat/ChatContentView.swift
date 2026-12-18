import SwiftUI
import WebKit

struct ChatContentView: View {
    @ObservedObject var viewModel: ChatViewModel
    let compactMode: Bool
    @StateObject private var browser = GeminiBrowser()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { browser.web.goBack() } label: { Image(systemName: "chevron.left") }
                    .disabled(!browser.canBack).help("Back")
                Button { browser.load() } label: { Image(systemName: "house") }.help("Gemini home")
                Button { browser.reload() } label: { Image(systemName: "arrow.clockwise") }
                    .keyboardShortcut("r").help("Reload")
                if browser.loading { ProgressView().controlSize(.small) }
                Spacer()
                Text(browser.host).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                Button("Open in Browser") { NSWorkspace.shared.open(GeminiBrowser.home) }
            }.padding(8)
            Divider()
            if browser.host == "accounts.google.com" {
                Button("Already signed in? Return to Gemini") { browser.load() }.padding(6)
            }
            if let error = browser.failure {
                Text(error).padding().textSelection(.enabled)
                Button("Try Again") { browser.load() }
                Spacer()
            } else {
                WebView(browser: browser, route: viewModel.currentRoute)
            }
        }
        .frame(minWidth: compactMode ? 380 : 600, minHeight: 360)
    }
}
