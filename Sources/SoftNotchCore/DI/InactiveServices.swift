import AppKit
import Foundation

// MARK: - Test Doubles (Inactive Services)

@MainActor
public final class InactiveMediaStream: MediaStreaming {
    public var current: NowPlayingState?
    public var onUpdate: ((NowPlayingState?) -> Void)?

    public init() {}
    public func start() {}
    public func stop() {}
    public func togglePlayPause() {}
    public func nextTrack() {}
    public func previousTrack() {}
    public func seek(to seconds: TimeInterval) {}
}

public struct InactiveLyricsProvider: LyricsProviding {
    public init() {}
    public func fetchLyrics(title: String, artist: String, duration: TimeInterval) async -> [LyricLine] { [] }
}

@MainActor
public final class InactiveSystemMetricsService: SystemMetricsProviding {
    public var snapshot = SystemMetricSnapshot()
    public var onUpdate: ((SystemMetricSnapshot) -> Void)?

    public init() {}
    public func start() {}
    public func stop() {}
}

@MainActor
public final class InactiveHaloSampler: HaloSampling {
    public var columns: [Double] = []
    public init() {}
    public func refresh(overlayRect: CGRect, on screen: NSScreen) {}
    public func gain(atNormalizedX x: Double) -> Double { 1.0 }
}

@MainActor
public final class InactiveHardwareHUDMonitor: HardwareHUDMonitoring {
    public var isAccessibilityGranted = false
    public var onEvent: ((HardwareHUDKeyEvent) -> Void)?
    public init() {}
    public func start(intercept: Bool) {}
    public func stop() {}
    public func setInterceptEnabled(_ enabled: Bool) {}
    public func requestAccessibilityPermission() {}
}

@MainActor
public final class InactiveConnectivityMonitor: ConnectivityMonitoring {
    public var onAlert: ((TemporaryAlertItem) -> Void)?
    public init() {}
    public func start() {}
    public func stop() {}
}

@MainActor
public final class InactiveDownloadsMonitor: DownloadsMonitoring {
    public var activeCount = 0
    public var progress = 0.0
    public var latestFileName = ""
    public var onChange: ((Int, Double, String) -> Void)?
    public init() {}
    public func start() {}
    public func stop() {}
}

@MainActor
public final class InactiveCalendarService: CalendarProviding {
    public var nextEventTitle: String?
    public var nextEventStartDate: Date?
    public var hasAccess = false
    public init() {}
    public func requestAccess() {}
    public func refresh() {}
}
