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

// Check moving content, not just stream creation. Inspect one pixel of our
// synthetic window and discard the buffer on the serial callback queue.
private final class WindowProbe: NSObject, SCStreamOutput {
    let queue = DispatchQueue(label: "GeminiIntel.screen.check")
    private var blue = false
    private var green = false
    private var frames = 0

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sample.isValid, let buffer = sample.imageBuffer,
              CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let data = CVPixelBufferGetBaseAddress(buffer) else { return }
        let row = CVPixelBufferGetHeight(buffer) / 2
        let col = CVPixelBufferGetWidth(buffer) / 2
        let pixel = data.advanced(by: row * CVPixelBufferGetBytesPerRow(buffer) + col * 4)
            .assumingMemoryBound(to: UInt8.self)
        frames += 1
        if Int(pixel[0]) > Int(pixel[1]) + 50 { blue = true }
        if blue && Int(pixel[1]) > Int(pixel[0]) + 50 { green = true }
    }

    func result() -> (Int, Bool) { queue.sync { (frames, blue && green) } }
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
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
                             styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = "GeminiIntel screen test"
        panel.backgroundColor = .blue
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        panel.display()
        defer { panel.orderOut(nil) }
        // The window server may publish a new window after orderFront returns.
        let id = CGWindowID(panel.windowNumber)
        var match: SCWindow?
        for _ in 0..<12 {
            try await Task.sleep(nanoseconds: 250_000_000)
            let content: SCShareableContent
            if #available(macOS 14.4, *) {
                content = try await SCShareableContent.currentProcess
            } else {
                content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            }
            match = content.windows.first { $0.windowID == id && $0.isOnScreen }
            if match != nil { break }
        }
        guard let target = match else { return "The test window was not visible to ScreenCaptureKit. Keep the app on screen and retry." }
        let filter = SCContentFilter(desktopIndependentWindow: target)
        let config = SCStreamConfiguration()
        config.width = 320
        config.height = 160
        config.showsCursor = false
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.capturesAudio = false
        let probe = WindowProbe()
        let stream = SCStream(filter: filter, configuration: config, delegate: nil)
        try stream.addStreamOutput(probe, type: .screen, sampleHandlerQueue: probe.queue)
        try await stream.startCapture()
        do {
            for _ in 0..<24 {
                if probe.result().0 > 0 { break }
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            panel.backgroundColor = .green
            panel.display()
            for _ in 0..<24 {
                if probe.result().1 { break }
                try await Task.sleep(nanoseconds: 100_000_000)
            }
        } catch {
            try? await stream.stopCapture()
            throw error
        }
        try await stream.stopCapture()
        let (frames, changed) = probe.result()
        return changed
            ? "Verified blue then green across \(frames) frames from the test window. Stream stopped."
            : "Received \(frames) frames but could not verify the colour change. Stream stopped."
    }
}
