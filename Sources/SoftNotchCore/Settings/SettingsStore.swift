import Foundation
import Combine
import ServiceManagement

@MainActor
public final class SettingsStore: ObservableObject {
    private let defaults: UserDefaults

    // MARK: - General
    @Published public var showMenuBarIcon: Bool { didSet { defaults.set(showMenuBarIcon, forKey: Keys.showMenuBarIcon) } }
    @Published public var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: Keys.launchAtLogin)
            applyLaunchAtLogin(launchAtLogin)
        }
    }

    // MARK: - Appearance & Geometry
    @Published public var surfaceMode: NotchSurfaceMode { didSet { defaults.set(surfaceMode.rawValue, forKey: Keys.surfaceMode) } }
    @Published public var displayTarget: NotchDisplayTarget { didSet { defaults.set(displayTarget.rawValue, forKey: Keys.displayTarget) } }
    @Published public var theme: NotchVisualTheme { didSet { defaults.set(theme.rawValue, forKey: Keys.theme) } }
    @Published public var compactWidth: Double { didSet { defaults.set(compactWidth, forKey: Keys.compactWidth) } }
    @Published public var expandedWidth: Double { didSet { defaults.set(expandedWidth, forKey: Keys.expandedWidth) } }
    @Published public var capsuleCornerRadius: Double { didSet { defaults.set(capsuleCornerRadius, forKey: Keys.capsuleCornerRadius) } }
    @Published public var capsuleTopOffset: Double { didSet { defaults.set(capsuleTopOffset, forKey: Keys.capsuleTopOffset) } }
    @Published public var showOutline: Bool { didSet { defaults.set(showOutline, forKey: Keys.showOutline) } }
    @Published public var expandOnHover: Bool { didSet { defaults.set(expandOnHover, forKey: Keys.expandOnHover) } }
    @Published public var showOnLockScreen: Bool { didSet { defaults.set(showOnLockScreen, forKey: Keys.showOnLockScreen) } }

    // MARK: - Glow & Alerts
    @Published public var haloEnabled: Bool { didSet { defaults.set(haloEnabled, forKey: Keys.haloEnabled) } }
    @Published public var haloBackdropAdaptive: Bool { didSet { defaults.set(haloBackdropAdaptive, forKey: Keys.haloBackdropAdaptive) } }
    @Published public var haloIntensity: Double { didSet { defaults.set(haloIntensity, forKey: Keys.haloIntensity) } }
    @Published public var chargingGlowEnabled: Bool { didSet { defaults.set(chargingGlowEnabled, forKey: Keys.chargingGlowEnabled) } }
    @Published public var replaceSystemHUD: Bool { didSet { defaults.set(replaceSystemHUD, forKey: Keys.replaceSystemHUD) } }

    @Published public var batteryAlertEnabled: Bool { didSet { defaults.set(batteryAlertEnabled, forKey: Keys.batteryAlertEnabled) } }
    @Published public var batteryThreshold: Int { didSet { defaults.set(batteryThreshold, forKey: Keys.batteryThreshold) } }
    @Published public var memoryAlertEnabled: Bool { didSet { defaults.set(memoryAlertEnabled, forKey: Keys.memoryAlertEnabled) } }
    @Published public var memoryThreshold: Int { didSet { defaults.set(memoryThreshold, forKey: Keys.memoryThreshold) } }
    @Published public var cpuAlertEnabled: Bool { didSet { defaults.set(cpuAlertEnabled, forKey: Keys.cpuAlertEnabled) } }
    @Published public var cpuThreshold: Int { didSet { defaults.set(cpuThreshold, forKey: Keys.cpuThreshold) } }
    @Published public var tempAlertEnabled: Bool { didSet { defaults.set(tempAlertEnabled, forKey: Keys.tempAlertEnabled) } }
    @Published public var tempThreshold: Int { didSet { defaults.set(tempThreshold, forKey: Keys.tempThreshold) } }

    // MARK: - Features & Privacy
    @Published public var lyricsEnabled: Bool { didSet { defaults.set(lyricsEnabled, forKey: Keys.lyricsEnabled) } }
    @Published public var clipboardHistoryEnabled: Bool { didSet { defaults.set(clipboardHistoryEnabled, forKey: Keys.clipboardHistoryEnabled) } }
    @Published public var downloadsMonitorEnabled: Bool { didSet { defaults.set(downloadsMonitorEnabled, forKey: Keys.downloadsMonitorEnabled) } }
    @Published public var calendarEnabled: Bool { didSet { defaults.set(calendarEnabled, forKey: Keys.calendarEnabled) } }

    private enum Keys {
        static let showMenuBarIcon = "SoftNotch.showMenuBarIcon"
        static let launchAtLogin = "SoftNotch.launchAtLogin"
        static let surfaceMode = "SoftNotch.surfaceMode"
        static let displayTarget = "SoftNotch.displayTarget"
        static let theme = "SoftNotch.theme"
        static let compactWidth = "SoftNotch.compactWidth"
        static let expandedWidth = "SoftNotch.expandedWidth"
        static let capsuleCornerRadius = "SoftNotch.capsuleCornerRadius"
        static let capsuleTopOffset = "SoftNotch.capsuleTopOffset"
        static let showOutline = "SoftNotch.showOutline"
        static let expandOnHover = "SoftNotch.expandOnHover"
        static let showOnLockScreen = "SoftNotch.showOnLockScreen"
        static let haloEnabled = "SoftNotch.haloEnabled"
        static let haloBackdropAdaptive = "SoftNotch.haloBackdropAdaptive"
        static let haloIntensity = "SoftNotch.haloIntensity"
        static let chargingGlowEnabled = "SoftNotch.chargingGlowEnabled"
        static let replaceSystemHUD = "SoftNotch.replaceSystemHUD"
        static let batteryAlertEnabled = "SoftNotch.batteryAlertEnabled"
        static let batteryThreshold = "SoftNotch.batteryThreshold"
        static let memoryAlertEnabled = "SoftNotch.memoryAlertEnabled"
        static let memoryThreshold = "SoftNotch.memoryThreshold"
        static let cpuAlertEnabled = "SoftNotch.cpuAlertEnabled"
        static let cpuThreshold = "SoftNotch.cpuThreshold"
        static let tempAlertEnabled = "SoftNotch.tempAlertEnabled"
        static let tempThreshold = "SoftNotch.tempThreshold"
        static let lyricsEnabled = "SoftNotch.lyricsEnabled"
        static let clipboardHistoryEnabled = "SoftNotch.clipboardHistoryEnabled"
        static let downloadsMonitorEnabled = "SoftNotch.downloadsMonitorEnabled"
        static let calendarEnabled = "SoftNotch.calendarEnabled"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        func bool(_ key: String, default fallback: Bool) -> Bool {
            defaults.object(forKey: key) as? Bool ?? fallback
        }
        func double(_ key: String, default fallback: Double) -> Double {
            defaults.object(forKey: key) as? Double ?? fallback
        }
        func int(_ key: String, default fallback: Int) -> Int {
            defaults.object(forKey: key) as? Int ?? fallback
        }

        self.showMenuBarIcon = bool(Keys.showMenuBarIcon, default: true)
        self.launchAtLogin = bool(Keys.launchAtLogin, default: false)
        self.surfaceMode = NotchSurfaceMode(rawValue: defaults.string(forKey: Keys.surfaceMode) ?? "") ?? .automatic
        self.displayTarget = NotchDisplayTarget(rawValue: defaults.string(forKey: Keys.displayTarget) ?? "") ?? .builtInOrMain
        self.theme = NotchVisualTheme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .obsidian
        self.compactWidth = max(200, min(360, double(Keys.compactWidth, default: 256)))
        self.expandedWidth = max(380, min(640, double(Keys.expandedWidth, default: 460)))
        self.capsuleCornerRadius = max(10, min(24, double(Keys.capsuleCornerRadius, default: 17)))
        self.capsuleTopOffset = max(4, min(32, double(Keys.capsuleTopOffset, default: 10)))
        self.showOutline = bool(Keys.showOutline, default: true)
        self.expandOnHover = bool(Keys.expandOnHover, default: true)
        self.showOnLockScreen = bool(Keys.showOnLockScreen, default: true)

        self.haloEnabled = bool(Keys.haloEnabled, default: true)
        self.haloBackdropAdaptive = bool(Keys.haloBackdropAdaptive, default: true)
        self.haloIntensity = max(0.1, min(1.5, double(Keys.haloIntensity, default: 0.9)))
        self.chargingGlowEnabled = bool(Keys.chargingGlowEnabled, default: true)
        self.replaceSystemHUD = bool(Keys.replaceSystemHUD, default: true)

        self.batteryAlertEnabled = bool(Keys.batteryAlertEnabled, default: true)
        self.batteryThreshold = int(Keys.batteryThreshold, default: 15)
        self.memoryAlertEnabled = bool(Keys.memoryAlertEnabled, default: true)
        self.memoryThreshold = int(Keys.memoryThreshold, default: 88)
        self.cpuAlertEnabled = bool(Keys.cpuAlertEnabled, default: true)
        self.cpuThreshold = int(Keys.cpuThreshold, default: 92)
        self.tempAlertEnabled = bool(Keys.tempAlertEnabled, default: true)
        self.tempThreshold = int(Keys.tempThreshold, default: 88)

        self.lyricsEnabled = bool(Keys.lyricsEnabled, default: false)
        self.clipboardHistoryEnabled = bool(Keys.clipboardHistoryEnabled, default: false)
        self.downloadsMonitorEnabled = bool(Keys.downloadsMonitorEnabled, default: true)
        self.calendarEnabled = bool(Keys.calendarEnabled, default: true)
    }

    public var alertThresholds: AlertThresholds {
        AlertThresholds(
            batteryAlertsEnabled: batteryAlertEnabled,
            batteryThreshold: batteryThreshold,
            temperatureAlertsEnabled: tempAlertEnabled,
            temperatureThreshold: Double(tempThreshold),
            memoryAlertsEnabled: memoryAlertEnabled,
            memoryThreshold: Double(memoryThreshold),
            cpuAlertsEnabled: cpuAlertEnabled,
            cpuThreshold: Double(cpuThreshold)
        )
    }

    private func applyLaunchAtLogin(_ enabled: Bool) {
        guard !AppEnvironment.isRunningTests else { return }
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Ignored when running outside an app bundle
            }
        }
    }
}
