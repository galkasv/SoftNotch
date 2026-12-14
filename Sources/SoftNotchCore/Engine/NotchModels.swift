import Foundation
import SwiftUI

// MARK: - Surface & Appearance

public enum NotchSurfaceMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case automatic
    case notch
    case dynamicIsland

    public var id: String { rawValue }
}

public enum NotchVisualTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case obsidian
    case glass
    case neon
    case midnight

    public var id: String { rawValue }

    public var strokeColor: Color {
        switch self {
        case .obsidian: return Color.white.opacity(0.16)
        case .glass: return Color.white.opacity(0.28)
        case .neon: return Color(red: 0.39, green: 0.90, blue: 0.82).opacity(0.55)
        case .midnight: return Color(red: 0.45, green: 0.65, blue: 1.0).opacity(0.32)
        }
    }

    public var accentColor: Color {
        switch self {
        case .obsidian: return Color(red: 0.91, green: 0.80, blue: 0.56)
        case .glass: return Color(red: 0.42, green: 0.82, blue: 1.0)
        case .neon: return Color(red: 0.24, green: 0.87, blue: 0.59)
        case .midnight: return Color(red: 0.46, green: 0.68, blue: 1.0)
        }
    }
}

public enum NotchDisplayTarget: String, CaseIterable, Codable, Identifiable, Sendable {
    case builtInOrMain
    case activeCursorScreen

    public var id: String { rawValue }
}

public enum ExpandedDeckTab: String, CaseIterable, Codable, Identifiable, Sendable {
    case media
    case activities
    case tray

    public var id: String { rawValue }
}

// MARK: - Priorities & Live Activities

public enum NotchContentPriority: Int, Comparable, Sendable {
    case idle = 0
    case nowPlaying = 10
    case calendar = 15
    case downloads = 20
    case airDrop = 25
    case timer = 30
    case focus = 35

    public static func < (lhs: NotchContentPriority, rhs: NotchContentPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public enum LiveActivityKind: Equatable, Sendable {
    case nowPlaying(title: String, artist: String, isPlaying: Bool, duration: TimeInterval, elapsed: TimeInterval, sourceBundleID: String?)
    case timer(remaining: TimeInterval, total: TimeInterval, label: String, isRunning: Bool)
    case downloads(activeCount: Int, progress: Double, latestFileName: String)
    case focus(name: String, symbol: String)
    case airDrop(fileCount: Int)
    case calendar(title: String, startsInMinutes: Int)
}

public struct LiveActivityItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let priority: NotchContentPriority
    public let kind: LiveActivityKind
    public let isExpandable: Bool

    public init(id: String, priority: NotchContentPriority, kind: LiveActivityKind, isExpandable: Bool = true) {
        self.id = id
        self.priority = priority
        self.kind = kind
        self.isExpandable = isExpandable
    }
}

// MARK: - Temporary Alerts & Glows

public enum GlowEffectStyle: Equatable, Sendable {
    case volume(level: Double, muted: Bool)
    case brightness(level: Double)
    case chargingPulse
    case alert(NotchAlertKind)
    case connectivity(Color)
}

public enum NotchAlertKind: String, Equatable, Sendable {
    case off
    case battery
    case temperature
    case memory
    case cpu

    public var glowColor: Color {
        switch self {
        case .off: return .clear
        case .battery: return Color(red: 1.0, green: 0.36, blue: 0.32)
        case .temperature: return Color(red: 1.0, green: 0.58, blue: 0.20)
        case .memory: return Color(red: 0.72, green: 0.44, blue: 1.0)
        case .cpu: return Color(red: 0.25, green: 0.78, blue: 1.0)
        }
    }
}

public enum TemporaryAlertKind: Equatable, Sendable {
    case volume(level: Double, muted: Bool)
    case brightness(level: Double)
    case chargingStarted(batteryPercent: Int?)
    case batteryFull
    case systemAlert(kind: NotchAlertKind, valueText: String)
    case wifi(connected: Bool, networkName: String?)
    case bluetooth(deviceName: String, batteryPercent: Int?)
    case vpn(connected: Bool, name: String)
    case externalDrive(volumeName: String)
    case notification(title: String, subtitle: String?, symbol: String)
}

public struct TemporaryAlertItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: TemporaryAlertKind
    public let duration: TimeInterval
    public let glow: GlowEffectStyle
    public let preemptsCurrent: Bool

    public init(
        id: String,
        kind: TemporaryAlertKind,
        duration: TimeInterval = 2.0,
        glow: GlowEffectStyle,
        preemptsCurrent: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.duration = duration
        self.glow = glow
        self.preemptsCurrent = preemptsCurrent
    }
}

// MARK: - Engine Presentation State

public enum NotchPresentationState: Equatable, Sendable {
    case hidden
    case compact
    case expanded
    case temporaryAlert
}

// MARK: - System Metrics & Alert Resolution

public struct SystemMetricSnapshot: Equatable, Sendable {
    public var cpuPercent: Double = 0
    public var ramUsedGB: Double = 0
    public var ramTotalGB: Double = 0
    public var temperatureCelsius: Double? = nil
    public var batteryPercent: Int? = nil
    public var batteryTimeRemainingMinutes: Int? = nil
    public var isCharging: Bool = false

    public init(
        cpuPercent: Double = 0,
        ramUsedGB: Double = 0,
        ramTotalGB: Double = 0,
        temperatureCelsius: Double? = nil,
        batteryPercent: Int? = nil,
        batteryTimeRemainingMinutes: Int? = nil,
        isCharging: Bool = false
    ) {
        self.cpuPercent = cpuPercent
        self.ramUsedGB = ramUsedGB
        self.ramTotalGB = ramTotalGB
        self.temperatureCelsius = temperatureCelsius
        self.batteryPercent = batteryPercent
        self.batteryTimeRemainingMinutes = batteryTimeRemainingMinutes
        self.isCharging = isCharging
    }

    public var ramPercent: Double {
        guard ramTotalGB > 0 else { return 0 }
        return min(100, max(0, (ramUsedGB / ramTotalGB) * 100.0))
    }
}

public struct AlertThresholds: Equatable, Sendable {
    public var batteryAlertsEnabled: Bool = true
    public var batteryThreshold: Int = 15
    public var temperatureAlertsEnabled: Bool = true
    public var temperatureThreshold: Double = 88
    public var memoryAlertsEnabled: Bool = true
    public var memoryThreshold: Double = 88
    public var cpuAlertsEnabled: Bool = true
    public var cpuThreshold: Double = 92

    public init(
        batteryAlertsEnabled: Bool = true,
        batteryThreshold: Int = 15,
        temperatureAlertsEnabled: Bool = true,
        temperatureThreshold: Double = 88,
        memoryAlertsEnabled: Bool = true,
        memoryThreshold: Double = 88,
        cpuAlertsEnabled: Bool = true,
        cpuThreshold: Double = 92
    ) {
        self.batteryAlertsEnabled = batteryAlertsEnabled
        self.batteryThreshold = min(50, max(5, batteryThreshold))
        self.temperatureAlertsEnabled = temperatureAlertsEnabled
        self.temperatureThreshold = min(110, max(60, temperatureThreshold))
        self.memoryAlertsEnabled = memoryAlertsEnabled
        self.memoryThreshold = min(99, max(50, memoryThreshold))
        self.cpuAlertsEnabled = cpuAlertsEnabled
        self.cpuThreshold = min(99, max(50, cpuThreshold))
    }

    public func resolve(_ snapshot: SystemMetricSnapshot) -> NotchAlertKind {
        if batteryAlertsEnabled,
           let battery = snapshot.batteryPercent,
           !snapshot.isCharging,
           battery <= batteryThreshold {
            return .battery
        }
        if temperatureAlertsEnabled,
           let temp = snapshot.temperatureCelsius,
           temp >= temperatureThreshold {
            return .temperature
        }
        if memoryAlertsEnabled,
           snapshot.ramTotalGB > 0,
           snapshot.ramPercent >= memoryThreshold {
            return .memory
        }
        if cpuAlertsEnabled,
           snapshot.cpuPercent >= cpuThreshold {
            return .cpu
        }
        return .off
    }
}

// MARK: - Power Transition Detector

public struct PowerTransitionDetector: Sendable {
    private var previousCharging: Bool?
    private var previousBattery: Int?

    public init() {}

    public mutating func update(isCharging: Bool, batteryPercent: Int?) -> TemporaryAlertKind? {
        defer {
            previousCharging = isCharging
            previousBattery = batteryPercent
        }
        guard let oldCharging = previousCharging else { return nil }
        if !oldCharging && isCharging {
            return .chargingStarted(batteryPercent: batteryPercent)
        }
        if isCharging,
           let nowBatt = batteryPercent,
           let oldBatt = previousBattery,
           oldBatt < 100,
           nowBatt >= 100 {
            return .batteryFull
        }
        return nil
    }
}
