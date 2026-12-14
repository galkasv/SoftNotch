import XCTest
@testable import SoftNotchCore

final class NotchGeometryTests: XCTestCase {
    func testAutomaticDetectsHardwareNotchAndExternalCapsule() {
        let notchedScreen = ScreenMetricsInput(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 944),
            safeAreaTopInset: 38,
            auxiliaryTopLeftMaxX: 660,
            auxiliaryTopRightMinX: 852
        )
        let notchedGeo = NotchGeometry.compute(input: notchedScreen, surfaceMode: .automatic)
        XCTAssertTrue(notchedGeo.hasHardwareNotch)
        XCTAssertFalse(notchedGeo.isDynamicIsland)
        XCTAssertEqual(notchedGeo.hardwareNotchWidth, 192, accuracy: 0.5)
        XCTAssertEqual(notchedGeo.topOffset, 0, accuracy: 0.5)

        let externalMonitor = ScreenMetricsInput(
            frame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
            visibleFrame: CGRect(x: 0, y: 0, width: 2560, height: 1415),
            safeAreaTopInset: 0,
            auxiliaryTopLeftMaxX: nil,
            auxiliaryTopRightMinX: nil
        )
        let capsuleGeo = NotchGeometry.compute(input: externalMonitor, surfaceMode: .automatic, capsuleTopOffset: 12)
        XCTAssertFalse(capsuleGeo.hasHardwareNotch)
        XCTAssertTrue(capsuleGeo.isDynamicIsland)
        XCTAssertEqual(capsuleGeo.centerX, 1280, accuracy: 0.5)
        XCTAssertEqual(capsuleGeo.topOffset, 12, accuracy: 0.5)
    }

    func testManualDynamicIslandOverrideOnNotchedDisplay() {
        let notchedScreen = ScreenMetricsInput(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 944),
            safeAreaTopInset: 38,
            auxiliaryTopLeftMaxX: 660,
            auxiliaryTopRightMinX: 852
        )
        let forcedCapsule = NotchGeometry.compute(input: notchedScreen, surfaceMode: .dynamicIsland, capsuleTopOffset: 14)
        XCTAssertTrue(forcedCapsule.isDynamicIsland)
        XCTAssertEqual(forcedCapsule.topOffset, 14, accuracy: 0.5)

        let content = forcedCapsule.contentFrame(width: 256, height: 34)
        XCTAssertEqual(content.midX, forcedCapsule.centerX, accuracy: 0.5)
        XCTAssertEqual(content.maxY, forcedCapsule.topY - 14, accuracy: 0.5)
    }
}
