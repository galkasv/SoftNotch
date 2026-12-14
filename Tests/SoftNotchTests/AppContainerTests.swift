import XCTest
@testable import SoftNotchCore

@MainActor
final class AppContainerTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "SoftNotchTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (defaults, suite)
    }

    func testContainerWiresMetricsChargingAndAlerts() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let metricsMock = InactiveSystemMetricsService()
        let mediaMock = InactiveMediaStream()
        let hudMock = InactiveHardwareHUDMonitor()

        let container = AppContainer(
            defaults: defaults,
            isRunningTests: true,
            mediaStream: mediaMock,
            metricsService: metricsMock,
            hardwareHUD: hudMock
        )

        // Initial non-charging baseline
        metricsMock.onUpdate?(SystemMetricSnapshot(cpuPercent: 12, ramUsedGB: 6, ramTotalGB: 16, batteryPercent: 64, isCharging: false))
        XCTAssertEqual(container.engine.activeSystemAlert, .off)

        // Plug in charger -> triggers chargingPulse glow
        metricsMock.onUpdate?(SystemMetricSnapshot(cpuPercent: 14, ramUsedGB: 6, ramTotalGB: 16, batteryPercent: 64, isCharging: true))
        XCTAssertEqual(container.engine.activeTemporaryAlert?.glow, .chargingPulse)

        // High memory -> triggers memory system alert
        metricsMock.onUpdate?(SystemMetricSnapshot(cpuPercent: 20, ramUsedGB: 15, ramTotalGB: 16, batteryPercent: 64, isCharging: true))
        XCTAssertEqual(container.engine.activeSystemAlert, .memory)

        // Media playback -> Live Activity
        mediaMock.onUpdate?(NowPlayingState(title: "Blinding Lights", artist: "The Weeknd", duration: 200, elapsed: 45, isPlaying: true))
        XCTAssertEqual(container.engine.activeLiveActivity?.id, "now-playing")

        // Hardware volume key -> HUD alert
        hudMock.onEvent?(.volume(level: 0.75, muted: false))
        XCTAssertEqual(container.engine.activeTemporaryAlert?.id, "hud-level")
    }
}
