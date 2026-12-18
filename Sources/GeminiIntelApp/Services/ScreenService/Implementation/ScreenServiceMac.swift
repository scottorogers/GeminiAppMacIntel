import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@MainActor
final class ScreenServiceMac {
    struct DisplayDescriptor: Identifiable, Hashable {
        let id: String
        let name: String
        let frameDescription: String
    }

    func displays() -> [DisplayDescriptor] {
        NSScreen.screens.enumerated().map { index, screen in
            let identifier = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue ?? "\(index + 1)"
            return DisplayDescriptor(
                id: identifier,
                name: "Display \(index + 1)",
                frameDescription: NSStringFromRect(screen.frame)
            )
        }
    }

    func screenNames() -> [String] {
        displays().map { "\($0.name) • \($0.frameDescription)" }
    }

    func capturePrimaryDisplayPNG() throws -> URL {
        let outputURL = GeminiIntelPaths.capturesDirectory()
            .appending(path: "capture-\(UUID().uuidString).png")

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        task.arguments = ["-x", "-m", "-t", "png", outputURL.path]
        try task.run()
        task.waitUntilExit()
        guard task.terminationStatus == 0, FileManager.default.fileExists(atPath: outputURL.path) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return outputURL
    }
}
