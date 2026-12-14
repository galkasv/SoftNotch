import XCTest
@testable import SoftNotchCore

@MainActor
final class MetricsAndHaloTests: XCTestCase {
    func testAlertThresholdsPriorityAndClamping() {
        let thresholds = AlertThresholds(
            batteryAlertsEnabled: true,
            batteryThreshold: 15,
            temperatureAlertsEnabled: true,
            temperatureThreshold: 88,
            memoryAlertsEnabled: true,
            memoryThreshold: 999, // clamped to 99
            cpuAlertsEnabled: true,
            cpuThreshold: 90
        )
        XCTAssertEqual(thresholds.memoryThreshold, 99)

        var snap = SystemMetricSnapshot(cpuPercent: 95, ramUsedGB: 8, ramTotalGB: 16, temperatureCelsius: 90, batteryPercent: 10, isCharging: false)
        XCTAssertEqual(thresholds.resolve(snap), .battery)

        snap.isCharging = true
        XCTAssertEqual(thresholds.resolve(snap), .temperature)

        snap.temperatureCelsius = 55
        XCTAssertEqual(thresholds.resolve(snap), .cpu)
    }

    func testHaloBackdropGainAndSmoothing() {
        XCTAssertEqual(HaloBackdropSampler.gain(forBrightness: 0), 1.0, accuracy: 0.0001)
        XCTAssertEqual(HaloBackdropSampler.gain(forBrightness: 1), 1.7, accuracy: 0.0001)
        XCTAssertEqual(HaloBackdropSampler.gain(forBrightness: 5), 1.7, accuracy: 0.0001)

        let split = (0..<64).map { $0 / 8 < 4 ? 0.0 : 1.0 }
        let smoothed = HaloBackdropSampler.smoothedColumns(split, width: 8, height: 8)
        XCTAssertEqual(smoothed.count, 8)
        XCTAssertTrue(smoothed.allSatisfy { abs($0 - 0.5) < 0.0001 })
    }

    func testLocalizationAndBatteryDurationFormatting() {
        let suite = "SoftNotchTests.L10n.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let l10n = L10n(defaults: defaults)
        l10n.set(.uk)
        XCTAssertEqual(l10n.tr("metric.battery"), "Батарея")
        XCTAssertEqual(SystemMetricsService.formatBatteryDuration(minutes: 165, l10n: l10n), "2г 45хв")

        l10n.set(.en)
        XCTAssertEqual(l10n.tr("metric.battery"), "Battery")
        XCTAssertEqual(SystemMetricsService.formatBatteryDuration(minutes: 165, l10n: l10n), "2h 45m")
    }
}
