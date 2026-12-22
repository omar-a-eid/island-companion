import AppKit
import CoreImage
import Observation
import SwiftUI
import os

struct NowPlaying: Codable, Equatable, Sendable {
    let title: String
    var artist: String?
    var track = ""
    var bundleID: String?
    var isPlaying: Bool
    var duration: Double?
    var elapsed: Double?
    var measuredAt: Double?

    func position(at now: Date) -> Double? {
        guard let elapsed else { return nil }
        let moved = isPlaying ? now.timeIntervalSince1970 - (measuredAt ?? now.timeIntervalSince1970) : 0
        return min(max(elapsed + moved, 0), duration ?? .infinity)
    }
}

enum PlayerCommand: UInt32 { case togglePlay = 2, next = 4, previous = 5 }

@MainActor @Observable
final class PlayerStore {
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "player")
    private static let restartDelay = Duration.seconds(30)

    private(set) var current: NowPlaying?
    private(set) var artwork: NSImage?
    /// The cover's main colour, bright enough to read on black.
    private(set) var tint: Color?
    /// Shows beside the closed notch: while playing, and for a moment after a pause.
    private(set) var isLive = false

    @ObservationIgnored private let bridge = PlayerBridge()
    @ObservationIgnored private let pauseTime: Duration
    @ObservationIgnored private var liveEnd: Task<Void, Never>?

    init(pauseTime: Duration = .seconds(30)) { self.pauseTime = pauseTime }

    func start() {
        Task {
            while !Task.isCancelled {
                do {
                    try await bridge.run(receive)
                    Self.logger.error("The player bridge ended")
                } catch {
                    Self.logger.error("The player bridge could not start: \(error)")
                }
                receive(.state(nil))
                try? await Task.sleep(for: Self.restartDelay)
            }
        }
    }

    func send(_ command: PlayerCommand) { bridge.send(command) }

    /// Shows the new position at once; the player confirms it a moment later.
    func seek(to seconds: Double) {
        guard current?.duration != nil else { return }
        let target = min(max(seconds, 0), current?.duration ?? 0)
        current?.elapsed = target
        current?.measuredAt = Date.now.timeIntervalSince1970
        bridge.seek(to: target)
    }

    func skip(by seconds: Double) {
        guard let position = current?.position(at: .now) else { return }
        seek(to: position + seconds)
    }

    func openPlayer() {
        guard let id = current?.bundleID, let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: .init())
    }

    func receive(_ message: PlayerMessage) {
        switch message {
        case .state(let playing):
            if playing?.track != current?.track { (artwork, tint) = (nil, nil) }
            current = playing
            updateLive()
        case .cover(let track, let data):
            guard track == current?.track, let image = NSImage(data: data) else { return }
            (artwork, tint) = (image, CoverColor.main(of: data).map { Color(nsColor: $0) })
        }
    }

    private func updateLive() {
        guard let current, !current.isPlaying else {
            liveEnd?.cancel()
            liveEnd = nil
            isLive = current != nil
            return
        }
        guard isLive, liveEnd == nil else { return }
        liveEnd = Task { [weak self, pauseTime] in
            try? await Task.sleep(for: pauseTime)
            guard !Task.isCancelled, let self else { return }
            self.isLive = false
            self.liveEnd = nil
        }
    }
}

enum CoverColor {
    private static let context = CIContext(options: [.workingColorSpace: NSNull()])

    static func main(of data: Data) -> NSColor? {
        guard let image = CIImage(data: data),
              let average = CIFilter(name: "CIAreaAverage", parameters: [kCIInputImageKey: image, kCIInputExtentKey: CIVector(cgRect: image.extent)])?.outputImage
        else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(average, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
        return readable(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255, blue: CGFloat(pixel[2]) / 255)
    }

    /// An average is usually dull and dark: keep its hue, lift the rest. Greys stay grey.
    static func readable(red: CGFloat, green: CGFloat, blue: CGFloat) -> NSColor {
        let color = NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
        let saturation = color.saturationComponent
        return NSColor(
            hue: color.hueComponent, saturation: saturation < 0.12 ? saturation : min(max(saturation * 1.4, 0.35), 0.7),
            brightness: max(color.brightnessComponent, 0.92), alpha: 1)
    }
}
