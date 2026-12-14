import XCTest
@testable import SoftNotchCore

@MainActor
final class NotchEngineTests: XCTestCase {
    func testLiveActivityPriorityOrdering() {
        let engine = NotchEngine(queuePacingDelay: 0)

        engine.upsertLiveActivity(
            LiveActivityItem(
                id: "now-playing",
                priority: .nowPlaying,
                kind: .nowPlaying(title: "Track", artist: "Artist", isPlaying: true, duration: 180, elapsed: 20, sourceBundleID: nil)
            )
        )
        XCTAssertEqual(engine.activeLiveActivity?.id, "now-playing")

        engine.upsertLiveActivity(
            LiveActivityItem(
                id: "timer",
                priority: .timer,
                kind: .timer(remaining: 120, total: 300, label: "Focus", isRunning: true)
            )
        )
        XCTAssertEqual(engine.activeLiveActivity?.id, "timer")

        engine.upsertLiveActivity(
            LiveActivityItem(
                id: "focus",
                priority: .focus,
                kind: .focus(name: "Work", symbol: "moon.fill")
            )
        )
        XCTAssertEqual(engine.activeLiveActivity?.id, "focus")

        engine.removeLiveActivity(id: "focus")
        XCTAssertEqual(engine.activeLiveActivity?.id, "timer")
    }

    func testTemporaryAlertCoalescingAndQueue() async throws {
        let engine = NotchEngine(queuePacingDelay: 0.01)

        engine.showTemporaryAlert(
            TemporaryAlertItem(id: "hud-level", kind: .volume(level: 0.3, muted: false), duration: 0.25, glow: .volume(level: 0.3, muted: false))
        )
        XCTAssertEqual(engine.presentationState, .temporaryAlert)
        XCTAssertEqual(engine.activeTemporaryAlert?.id, "hud-level")

        // Coalesce same ID
        engine.showTemporaryAlert(
            TemporaryAlertItem(id: "hud-level", kind: .volume(level: 0.6, muted: false), duration: 0.25, glow: .volume(level: 0.6, muted: false))
        )
        if case .volume(let lvl, _) = engine.activeTemporaryAlert?.kind {
            XCTAssertEqual(lvl, 0.6, accuracy: 0.001)
        } else {
            XCTFail("Expected coalesced volume alert")
        }

        // Queue second distinct alert
        engine.showTemporaryAlert(
            TemporaryAlertItem(id: "charging", kind: .chargingStarted(batteryPercent: 80), duration: 0.2, glow: .chargingPulse)
        )

        try await Task.sleep(nanoseconds: 340_000_000)
        XCTAssertEqual(engine.activeTemporaryAlert?.id, "charging")

        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertNil(engine.activeTemporaryAlert)
        XCTAssertEqual(engine.presentationState, .compact)
    }

    func testExpandCollapseSwipeDismissAndRestore() {
        let engine = NotchEngine(queuePacingDelay: 0)
        XCTAssertEqual(engine.presentationState, .compact)

        engine.expand(tab: .activities)
        XCTAssertEqual(engine.presentationState, .expanded)
        XCTAssertEqual(engine.selectedDeckTab, .activities)

        engine.handleSwipeDismiss()
        XCTAssertEqual(engine.presentationState, .compact)

        // Dismiss idle capsule
        engine.handleSwipeDismiss()
        XCTAssertEqual(engine.presentationState, .hidden)
        XCTAssertTrue(engine.canRestoreDismissed)

        engine.restoreDismissed()
        XCTAssertEqual(engine.presentationState, .compact)
        XCTAssertFalse(engine.canRestoreDismissed)
    }
}
