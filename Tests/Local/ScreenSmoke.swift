import AppKit
@main
struct ScreenSmoke {
    @MainActor static func main() {
        guard #available(macOS 14.4, *) else { exit(77) }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            do {
                let result = try await MediaChecks.screen()
                print(result)
                exit(result.hasPrefix("Verified") ? 0 : 1)
            } catch { print(error); exit(1) }
        }
        app.run()
    }
}
