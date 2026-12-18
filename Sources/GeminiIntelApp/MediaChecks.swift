import AppKit
import AVFoundation
import ScreenCaptureKit

// Keep buffers on a private serial queue. Only counts leave the callback.
private final class SampleCounter: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, AVCaptureVideoDataOutputSampleBufferDelegate {
    let queue = DispatchQueue(label: "GeminiIntel.media.check")
    var count = 0
    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard CMSampleBufferDataIsReady(sample) else { return }
        if output is AVCaptureVideoDataOutput {
            if CMSampleBufferGetImageBuffer(sample) != nil { count += 1 }
        } else {
            count += CMSampleBufferGetNumSamples(sample)
        }
    }

    func run(_ type: AVMediaType) throws -> Int {
        guard let device = AVCaptureDevice.default(for: type) else { throw CheckError.unavailable }
        let input = try AVCaptureDeviceInput(device: device)
        let session = AVCaptureSession()
        guard session.canAddInput(input) else { throw CheckError.unavailable }
        session.addInput(input)
        let output: AVCaptureOutput
        if type == .audio {
            let audio = AVCaptureAudioDataOutput()
            audio.setSampleBufferDelegate(self, queue: queue)
            output = audio
        } else {
            let video = AVCaptureVideoDataOutput()
            video.alwaysDiscardsLateVideoFrames = true
            video.setSampleBufferDelegate(self, queue: queue)
            output = video
        }
        guard session.canAddOutput(output) else { throw CheckError.unavailable }
        session.addOutput(output)
        session.startRunning()
        defer { session.stopRunning() }
        Thread.sleep(forTimeInterval: 2)
        return queue.sync { count }
    }
}

private enum CheckError: LocalizedError {
    case unavailable
    var errorDescription: String? { "No compatible device or capture source is available." }
}

@MainActor
enum MediaChecks {
    static func device(_ type: AVMediaType) async throws -> String {
        guard await AVCaptureDevice.requestAccess(for: type) else {
            return "Access is off. Enable GeminiIntel in System Settings → Privacy & Security, then retry."
        }
        let count = try await Task.detached { try SampleCounter().run(type) }.value
        let unit = type == .audio ? "audio samples" : "camera frames"
        return count > 0 ? "Received \(count) \(unit). Capture stopped." : "No \(unit) received. Check the default device and retry."
    }

    @available(macOS 14.0, *)
    static func screen() async throws -> String {
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            return "Screen access is off. Enable GeminiIntel in System Settings → Privacy & Security → Screen & System Audio Recording, then reopen the app."
        }
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
                             styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = "GeminiIntel screen test"
        panel.backgroundColor = .systemBlue
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        panel.display()
        defer { panel.orderOut(nil) }
        // The window server may publish a new window after orderFront returns.
        let id = CGWindowID(panel.windowNumber)
        var match: SCWindow?
        for _ in 0..<12 {
            try await Task.sleep(nanoseconds: 250_000_000)
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
            match = content.windows.first { $0.windowID == id && $0.isOnScreen }
            if match != nil { break }
        }
        guard let target = match else { return "The test window was not visible to ScreenCaptureKit. Keep the app on screen and retry." }
        let filter = SCContentFilter(desktopIndependentWindow: target)
        let config = SCStreamConfiguration()
        config.width = 320
        config.height = 160
        config.showsCursor = false
        for color in [NSColor.systemBlue, .systemGreen] {
            panel.backgroundColor = color
            panel.display()
            try await Task.sleep(nanoseconds: 200_000_000)
            let frame = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            guard frame.width > 0, frame.height > 0 else { throw CheckError.unavailable }
        }
        return "Received two frames from the test window only. Capture stopped."
    }
}
