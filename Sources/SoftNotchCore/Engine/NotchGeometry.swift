import AppKit
import CoreGraphics

public struct ScreenMetricsInput: Equatable, Sendable {
    public let frame: CGRect
    public let visibleFrame: CGRect
    public let safeAreaTopInset: CGFloat
    public let auxiliaryTopLeftMaxX: CGFloat?
    public let auxiliaryTopRightMinX: CGFloat?
    public let backingScaleFactor: CGFloat
    public let isBuiltIn: Bool

    public init(
        frame: CGRect,
        visibleFrame: CGRect,
        safeAreaTopInset: CGFloat,
        auxiliaryTopLeftMaxX: CGFloat?,
        auxiliaryTopRightMinX: CGFloat?,
        backingScaleFactor: CGFloat = 2.0,
        isBuiltIn: Bool = true
    ) {
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.safeAreaTopInset = safeAreaTopInset
        self.auxiliaryTopLeftMaxX = auxiliaryTopLeftMaxX
        self.auxiliaryTopRightMinX = auxiliaryTopRightMinX
        self.backingScaleFactor = backingScaleFactor
        self.isBuiltIn = isBuiltIn
    }

    @MainActor
    public static func from(screen: NSScreen) -> ScreenMetricsInput {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        let displayID = number?.uint32Value ?? CGMainDisplayID()
        let isBuiltIn = CGDisplayIsBuiltin(displayID) != 0
        return ScreenMetricsInput(
            frame: screen.frame,
            visibleFrame: screen.visibleFrame,
            safeAreaTopInset: screen.safeAreaInsets.top,
            auxiliaryTopLeftMaxX: screen.auxiliaryTopLeftArea?.maxX,
            auxiliaryTopRightMinX: screen.auxiliaryTopRightArea?.minX,
            backingScaleFactor: screen.backingScaleFactor,
            isBuiltIn: isBuiltIn
        )
    }
}

public struct NotchGeometry: Equatable, Sendable {
    public let screenFrame: CGRect
    public let hasHardwareNotch: Bool
    public let isDynamicIsland: Bool
    public let hardwareNotchWidth: CGFloat
    public let hardwareNotchHeight: CGFloat
    public let centerX: CGFloat
    public let topY: CGFloat
    public let topOffset: CGFloat
    public let backingScale: CGFloat

    public static func compute(
        input: ScreenMetricsInput,
        surfaceMode: NotchSurfaceMode,
        capsuleTopOffset: CGFloat = 10
    ) -> NotchGeometry {
        let hasHardwareNotch = input.safeAreaTopInset > 0

        let resolvedIsland: Bool
        switch surfaceMode {
        case .automatic:
            resolvedIsland = !hasHardwareNotch
        case .notch:
            resolvedIsland = false
        case .dynamicIsland:
            resolvedIsland = true
        }

        let notchHeight: CGFloat = hasHardwareNotch ? max(32, input.safeAreaTopInset) : 34
        let notchWidth: CGFloat
        if let leftMax = input.auxiliaryTopLeftMaxX,
           let rightMin = input.auxiliaryTopRightMinX,
           rightMin > leftMax {
            notchWidth = rightMin - leftMax
        } else {
            notchWidth = 186
        }

        let centerX: CGFloat
        if let leftMax = input.auxiliaryTopLeftMaxX,
           let rightMin = input.auxiliaryTopRightMinX,
           rightMin > leftMax {
            centerX = (leftMax + rightMin) * 0.5
        } else {
            centerX = input.frame.midX
        }

        let offset = resolvedIsland ? max(4, capsuleTopOffset) : 0

        return NotchGeometry(
            screenFrame: input.frame,
            hasHardwareNotch: hasHardwareNotch,
            isDynamicIsland: resolvedIsland,
            hardwareNotchWidth: notchWidth,
            hardwareNotchHeight: notchHeight,
            centerX: centerX,
            topY: input.frame.maxY,
            topOffset: offset,
            backingScale: input.backingScaleFactor
        )
    }

    @MainActor
    public static func selectScreen(
        target: NotchDisplayTarget,
        screens: [NSScreen] = NSScreen.screens,
        mouseLocation: CGPoint = NSEvent.mouseLocation
    ) -> NSScreen? {
        switch target {
        case .activeCursorScreen:
            if let underMouse = screens.first(where: { $0.frame.contains(mouseLocation) }) {
                return underMouse
            }
            return NSScreen.main ?? screens.first
        case .builtInOrMain:
            if let builtIn = screens.first(where: { ScreenMetricsInput.from(screen: $0).isBuiltIn }) {
                return builtIn
            }
            return NSScreen.main ?? screens.first
        }
    }

    public func contentFrame(width: CGFloat, height: CGFloat) -> CGRect {
        let clampedW = max(hardwareNotchWidth, width)
        let clampedH = max(hardwareNotchHeight, height)
        return CGRect(
            x: centerX - clampedW * 0.5,
            y: topY - topOffset - clampedH,
            width: clampedW,
            height: clampedH
        )
    }

    /// Larger overlay window bounds accommodating halo glow spill without clipping.
    public func overlayWindowFrame(contentSize: CGSize, glowPadding: CGFloat = 28) -> CGRect {
        let w = contentSize.width + glowPadding * 2
        let h = contentSize.height + glowPadding + topOffset
        return CGRect(
            x: centerX - w * 0.5,
            y: topY - h,
            width: w,
            height: h
        )
    }
}
