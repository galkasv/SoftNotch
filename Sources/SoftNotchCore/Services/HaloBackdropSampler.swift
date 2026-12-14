import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

/// Samples a narrow top strip behind the notch/capsule in memory (no frames saved)
/// to adapt halo glow contrast to light or dark wallpapers.
@MainActor
public final class HaloBackdropSampler: HaloSampling, ObservableObject {
    @Published public private(set) var columns: [Double] = []
    private var values: [Double] = []
    private var isBusy = false
    private var lastRequested: TimeInterval = -100

    public let sampleWidth = 256
    public let sampleHeight = 24

    public init() {}

    public static func gain(forBrightness brightness: Double) -> Double {
        1.0 + 0.70 * max(0.0, min(1.0, brightness))
    }

    public static func smoothedColumns(_ values: [Double], width: Int, height: Int) -> [Double] {
        guard values.count == width * height, width > 0, height > 0 else { return [] }
        let means = (0..<width).map { x in
            (0..<height).reduce(0.0) { $0 + values[$1 * width + x] } / Double(height)
        }
        return (0..<width).map { x in
            var sum = 0.0
            var weight = 0.0
            for offset in -9...9 {
                let k = exp(-Double(offset * offset) / 18.0)
                let clampedX = max(0, min(width - 1, x + offset))
                sum += means[clampedX] * k
                weight += k
            }
            return sum / weight
        }
    }

    public func gain(atNormalizedX x: Double) -> Double {
        guard columns.count == sampleWidth else { return 1.0 }
        let fx = max(0.0, min(Double(sampleWidth - 1), x * Double(sampleWidth - 1)))
        let i = Int(fx)
        let j = min(sampleWidth - 1, i + 1)
        let frac = fx - Double(i)
        let brightness = columns[i] * (1.0 - frac) + columns[j] * frac
        return Self.gain(forBrightness: brightness)
    }

    public func refresh(overlayRect: CGRect, on screen: NSScreen) {
        let now = ProcessInfo.processInfo.systemUptime
        guard !isBusy, now - lastRequested > 0.8, CGPreflightScreenCaptureAccess() else { return }
        lastRequested = now
        isBusy = true

        let displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
        let screenFrame = screen.frame
        let sourceRect = CGRect(
            x: max(0, overlayRect.minX - screenFrame.minX),
            y: max(0, screenFrame.maxY - overlayRect.maxY),
            width: max(1, overlayRect.width),
            height: max(1, overlayRect.height)
        )

        Task { @MainActor in
            defer { self.isBusy = false }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let display = content.displays.first(where: { $0.displayID == displayID }) else { return }
                let ownPID = ProcessInfo.processInfo.processIdentifier
                let ownWindows = content.windows.filter { $0.owningApplication?.processID == ownPID }
                let filter = SCContentFilter(display: display, excludingWindows: ownWindows)

                let config = SCStreamConfiguration()
                config.width = sampleWidth
                config.height = sampleHeight
                config.showsCursor = false
                config.sourceRect = sourceRect

                let cgImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
                guard let ctx = CGContext(
                    data: nil,
                    width: sampleWidth,
                    height: sampleHeight,
                    bitsPerComponent: 8,
                    bytesPerRow: sampleWidth * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: bitmapInfo
                ), let data = ctx.data else { return }

                ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: sampleWidth, height: sampleHeight))
                let bytes = data.bindMemory(to: UInt8.self, capacity: sampleWidth * sampleHeight * 4)
                var next = [Double](repeating: 0, count: sampleWidth * sampleHeight)
                for i in next.indices {
                    let luma = (0.2126 * Double(bytes[i * 4]) + 0.7152 * Double(bytes[i * 4 + 1]) + 0.0722 * Double(bytes[i * 4 + 2])) / 255.0
                    next[i] = values.count == next.count ? values[i] * 0.65 + luma * 0.35 : luma
                }
                self.values = next
                self.columns = Self.smoothedColumns(next, width: sampleWidth, height: sampleHeight)
            } catch {
                self.values = []
                self.columns = []
            }
        }
    }
}
