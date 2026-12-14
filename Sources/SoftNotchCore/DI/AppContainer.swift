import Foundation
import Combine

@MainActor
public final class AppContainer: ObservableObject {
    public let settings: SettingsStore
    public let l10n: L10n
    public let engine: NotchEngine

    public let mediaStream: any MediaStreaming
    public let lyricsProvider: any LyricsProviding
    public let metricsService: any SystemMetricsProviding
    public let haloSampler: any HaloSampling
    public let hardwareHUD: any HardwareHUDMonitoring
    public let connectivityMonitor: any ConnectivityMonitoring
    public let downloadsMonitor: any DownloadsMonitoring
    public let calendarService: any CalendarProviding

    public let clipboardStore: ClipboardStore
    public let fileTray: FileTrayStore
    public let quickNotes: QuickNotesStore
    public let timerController: NotchTimerController

    private var powerDetector = PowerTransitionDetector()
    private var lastAlertKind: NotchAlertKind = .off
    private var cancellables = Set<AnyCancellable>()

    public init(
        defaults: UserDefaults = .standard,
        isRunningTests: Bool? = nil,
        mediaStream: (any MediaStreaming)? = nil,
        lyricsProvider: (any LyricsProviding)? = nil,
        metricsService: (any SystemMetricsProviding)? = nil,
        haloSampler: (any HaloSampling)? = nil,
        hardwareHUD: (any HardwareHUDMonitoring)? = nil,
        connectivityMonitor: (any ConnectivityMonitoring)? = nil,
        downloadsMonitor: (any DownloadsMonitoring)? = nil,
        calendarService: (any CalendarProviding)? = nil
    ) {
        let runningTests = isRunningTests ?? AppEnvironment.isRunningTests

        let settings = SettingsStore(defaults: defaults)
        self.settings = settings
        self.l10n = runningTests ? L10n(defaults: defaults) : L10n.shared
        self.engine = NotchEngine()

        self.mediaStream = mediaStream ?? (runningTests ? InactiveMediaStream() : MediaRemoteService())
        self.lyricsProvider = lyricsProvider ?? (runningTests ? InactiveLyricsProvider() : LRCLIBLyricsProvider())
        self.metricsService = metricsService ?? (runningTests ? InactiveSystemMetricsService() : SystemMetricsService())
        self.haloSampler = haloSampler ?? (runningTests ? InactiveHaloSampler() : HaloBackdropSampler())
        self.hardwareHUD = hardwareHUD ?? (runningTests ? InactiveHardwareHUDMonitor() : HardwareHUDMonitor())
        self.connectivityMonitor = connectivityMonitor ?? (runningTests ? InactiveConnectivityMonitor() : PowerAndConnectivityService())
        self.downloadsMonitor = downloadsMonitor ?? (runningTests ? InactiveDownloadsMonitor() : FolderDownloadsMonitor())
        self.calendarService = calendarService ?? (runningTests ? InactiveCalendarService() : CalendarService())

        self.clipboardStore = ClipboardStore(defaults: defaults)
        self.fileTray = FileTrayStore(defaults: defaults)
        self.quickNotes = QuickNotesStore(defaults: defaults)
        self.timerController = NotchTimerController()

        wireBindings()
    }

    public func startServices() {
        mediaStream.start()
        metricsService.start()
        hardwareHUD.start(intercept: settings.replaceSystemHUD)
        connectivityMonitor.start()
        if settings.downloadsMonitorEnabled {
            downloadsMonitor.start()
        }
        if settings.calendarEnabled {
            calendarService.refresh()
        }
        if settings.clipboardHistoryEnabled {
            clipboardStore.start()
        }
    }

    public func stopServices() {
        mediaStream.stop()
        metricsService.stop()
        hardwareHUD.stop()
        connectivityMonitor.stop()
        downloadsMonitor.stop()
        clipboardStore.stop()
    }

    private func wireBindings() {
        // Now Playing -> Live Activity
        mediaStream.onUpdate = { [weak self] state in
            guard let self else { return }
            if let state, !state.title.isEmpty {
                let activity = LiveActivityItem(
                    id: "now-playing",
                    priority: .nowPlaying,
                    kind: .nowPlaying(
                        title: state.title,
                        artist: state.artist,
                        isPlaying: state.isPlaying,
                        duration: state.duration,
                        elapsed: state.elapsed,
                        sourceBundleID: state.sourceBundleID
                    )
                )
                self.engine.upsertLiveActivity(activity)
            } else {
                self.engine.removeLiveActivity(id: "now-playing")
            }
        }

        // Background battery & threshold monitoring for charging pulse and system alert glows
        metricsService.onUpdate = { [weak self] snapshot in
            guard let self else { return }
            if let powerAlert = self.powerDetector.update(
                isCharging: snapshot.isCharging,
                batteryPercent: snapshot.batteryPercent
            ) {
                switch powerAlert {
                case .chargingStarted(let pct):
                    if self.settings.chargingGlowEnabled {
                        self.engine.showTemporaryAlert(
                            TemporaryAlertItem(
                                id: "charging-pulse",
                                kind: .chargingStarted(batteryPercent: pct),
                                duration: 2.6,
                                glow: .chargingPulse
                            )
                        )
                    }
                case .batteryFull:
                    self.engine.showTemporaryAlert(
                        TemporaryAlertItem(
                            id: "battery-full",
                            kind: .batteryFull,
                            duration: 2.4,
                            glow: .chargingPulse
                        )
                    )
                default:
                    break
                }
            }

            let alertKind = self.settings.alertThresholds.resolve(snapshot)
            self.engine.setSystemAlert(alertKind)
            if alertKind != .off && alertKind != self.lastAlertKind {
                let text: String
                switch alertKind {
                case .battery:
                    text = "\(snapshot.batteryPercent ?? 0)%"
                case .temperature:
                    text = "\(Int((snapshot.temperatureCelsius ?? 0).rounded()))°C"
                case .memory:
                    text = "\(Int(snapshot.ramPercent.rounded()))%"
                case .cpu:
                    text = "\(Int(snapshot.cpuPercent.rounded()))%"
                case .off:
                    text = ""
                }
                self.engine.showTemporaryAlert(
                    TemporaryAlertItem(
                        id: "system-alert-\(alertKind.rawValue)",
                        kind: .systemAlert(kind: alertKind, valueText: text),
                        duration: 2.5,
                        glow: .alert(alertKind)
                    )
                )
            }
            self.lastAlertKind = alertKind
        }

        // Hardware Volume / Brightness HUD
        hardwareHUD.onEvent = { [weak self] event in
            guard let self else { return }
            switch event {
            case .volume(let level, let muted):
                self.engine.showTemporaryAlert(
                    TemporaryAlertItem(
                        id: "hud-level",
                        kind: .volume(level: level, muted: muted),
                        duration: 1.4,
                        glow: .volume(level: level, muted: muted),
                        preemptsCurrent: true
                    )
                )
            case .brightness(let level):
                self.engine.showTemporaryAlert(
                    TemporaryAlertItem(
                        id: "hud-level",
                        kind: .brightness(level: level),
                        duration: 1.4,
                        glow: .brightness(level: level),
                        preemptsCurrent: true
                    )
                )
            }
        }

        // Connectivity & External Drives
        connectivityMonitor.onAlert = { [weak self] alert in
            self?.engine.showTemporaryAlert(alert)
        }

        // Downloads Live Activity
        downloadsMonitor.onChange = { [weak self] count, progress, latestName in
            guard let self else { return }
            if count > 0 {
                self.engine.upsertLiveActivity(
                    LiveActivityItem(
                        id: "downloads",
                        priority: .downloads,
                        kind: .downloads(activeCount: count, progress: progress, latestFileName: latestName)
                    )
                )
            } else {
                self.engine.removeLiveActivity(id: "downloads")
            }
        }

        // Timer Live Activity
        timerController.onStateChange = { [weak self] active, remaining, total, label, isRunning in
            guard let self else { return }
            if active {
                self.engine.upsertLiveActivity(
                    LiveActivityItem(
                        id: "timer",
                        priority: .timer,
                        kind: .timer(remaining: remaining, total: total, label: label, isRunning: isRunning)
                    )
                )
            } else {
                self.engine.removeLiveActivity(id: "timer")
            }
        }

        // Settings reactive sync
        settings.$replaceSystemHUD
            .dropFirst()
            .sink { [weak self] enabled in
                self?.hardwareHUD.setInterceptEnabled(enabled)
            }
            .store(in: &cancellables)

        settings.$clipboardHistoryEnabled
            .dropFirst()
            .sink { [weak self] enabled in
                if enabled {
                    self?.clipboardStore.start()
                } else {
                    self?.clipboardStore.stop()
                    self?.clipboardStore.clear()
                }
            }
            .store(in: &cancellables)
    }

    public func triggerDemoGlowSequence() {
        engine.showTemporaryAlert(
            TemporaryAlertItem(
                id: "demo-charging",
                kind: .chargingStarted(batteryPercent: metricsService.snapshot.batteryPercent ?? 82),
                duration: 2.4,
                glow: .chargingPulse
            )
        )
        engine.showTemporaryAlert(
            TemporaryAlertItem(
                id: "demo-brightness",
                kind: .brightness(level: 0.78),
                duration: 1.5,
                glow: .brightness(level: 0.78)
            )
        )
    }
}
