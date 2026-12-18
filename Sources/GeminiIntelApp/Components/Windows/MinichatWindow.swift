import AppKit
import SwiftUI

@MainActor
private final class MiniPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class MinichatWindow: NSWindowController {
    let viewModel: MinichatViewModel

    init(chatService: RobinChatServiceImpl, chatStore: ChatStore) {
        self.viewModel = MinichatViewModel(chatService: chatService, chatStore: chatStore)

        let contentView = ChatContentView(
            viewModel: viewModel.chatViewModel,
            compactMode: true
        )

        let hostingController = NSHostingController(rootView: contentView)

        let window = MiniPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 560),
                               styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        window.contentViewController = hostingController
        window.hidesOnDeactivate = false
        window.isFloatingPanel = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.title = "Gemini Mini"
        window.identifier = NSUserInterfaceItemIdentifier("window.minichat")
        window.setContentSize(NSSize(width: 420, height: 560))
        window.titlebarAppearsTransparent = false
        window.isReleasedWhenClosed = false
        window.level = .floating

        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(prefillText: String? = nil) {
        if let prefillText, !prefillText.isEmpty {
            viewModel.chatViewModel.inputText = prefillText
        }
        guard let window else { return }
        if !window.isVisible, let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main {
            let area = screen.visibleFrame
            let width = min(area.width, window.frame.width)
            let height = min(area.height, window.frame.height)
            window.setFrame(NSRect(x: area.midX - width / 2, y: area.midY - height / 2,
                                   width: width, height: height), display: true)
        }
        window.makeKeyAndOrderFront(nil)
    }
}
