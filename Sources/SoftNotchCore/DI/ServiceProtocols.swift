import AppKit
import Foundation

public enum AppEnvironment {
    public static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }
}

// MARK: - Media

public struct NowPlayingState: Equatable {
    public var title: String
    public var artist: String
    public var duration: TimeInterval
    public var elapsed: TimeInterval
    public var isPlaying: Bool
    public var artwork: NSImage?
    public var sourceBundleID: String?
    public var accentColor: NSColor?

    public init(
        title: String,
        artist: String = "",
        duration: TimeInterval = 0,
        elapsed: TimeInterval = 0,
        isPlaying: Bool = false,
        artwork: NSImage? = nil,
        sourceBundleID: String? = nil,
        accentColor: NSColor? = nil
    ) {
        self.title = title
        self.artist = artist
        self.duration = duration
        self.elapsed = elapsed
        self.isPlaying = isPlaying
        self.artwork = artwork
        self.sourceBundleID = sourceBundleID
        self.accentColor = accentColor
    }

    public static func == (lhs: NowPlayingState, rhs: NowPlayingState) -> Bool {
        lhs.title == rhs.title &&
        lhs.artist == rhs.artist &&
        lhs.duration == rhs.duration &&
        lhs.elapsed == rhs.elapsed &&
        lhs.isPlaying == rhs.isPlaying &&
        lhs.sourceBundleID == rhs.sourceBundleID
    }
}

public struct LyricLine: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let time: TimeInterval?
    public let text: String

    public init(id: UUID = UUID(), time: TimeInterval?, text: String) {
        self.id = id
        self.time = time
        self.text = text
    }
}

@MainActor
public protocol MediaStreaming: AnyObject {
    var current: NowPlayingState? { get }
    var onUpdate: ((NowPlayingState?) -> Void)? { get set }
    func start()
    func stop()
    func togglePlayPause()
    func nextTrack()
    func previousTrack()
    func seek(to seconds: TimeInterval)
}

public protocol LyricsProviding: Sendable {
    func fetchLyrics(title: String, artist: String, duration: TimeInterval) async -> [LyricLine]
}

// MARK: - System Metrics & Halo

@MainActor
public protocol SystemMetricsProviding: AnyObject {
    var snapshot: SystemMetricSnapshot { get }
    var onUpdate: ((SystemMetricSnapshot) -> Void)? { get set }
    func start()
    func stop()
}

@MainActor
public protocol HaloSampling: AnyObject {
    var columns: [Double] { get }
    func refresh(overlayRect: CGRect, on screen: NSScreen)
    func gain(atNormalizedX x: Double) -> Double
}

// MARK: - Hardware HUD & Connectivity

public enum HardwareHUDKeyEvent: Equatable, Sendable {
    case volume(level: Double, muted: Bool)
    case brightness(level: Double)
}

@MainActor
public protocol HardwareHUDMonitoring: AnyObject {
    var isAccessibilityGranted: Bool { get }
    var onEvent: ((HardwareHUDKeyEvent) -> Void)? { get set }
    func start(intercept: Bool)
    func stop()
    func setInterceptEnabled(_ enabled: Bool)
    func requestAccessibilityPermission()
}

@MainActor
public protocol ConnectivityMonitoring: AnyObject {
    var onAlert: ((TemporaryAlertItem) -> Void)? { get set }
    func start()
    func stop()
}

// MARK: - Productivity & Tools

@MainActor
public protocol DownloadsMonitoring: AnyObject {
    var activeCount: Int { get }
    var progress: Double { get }
    var latestFileName: String { get }
    var onChange: ((Int, Double, String) -> Void)? { get set }
    func start()
    func stop()
}

@MainActor
public protocol CalendarProviding: AnyObject {
    var nextEventTitle: String? { get }
    var nextEventStartDate: Date? { get }
    var hasAccess: Bool { get }
    func requestAccess()
    func refresh()
}
