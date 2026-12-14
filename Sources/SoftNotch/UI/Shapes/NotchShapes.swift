import SwiftUI

/// Smooth concave-ear notch shape anchored to the top display edge.
public struct NotchShape: Shape {
    public var topCornerRadius: CGFloat
    public var bottomCornerRadius: CGFloat

    public init(topCornerRadius: CGFloat = 10, bottomCornerRadius: CGFloat = 16) {
        self.topCornerRadius = topCornerRadius
        self.bottomCornerRadius = bottomCornerRadius
    }

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let topR = min(topCornerRadius, rect.width * 0.2, rect.height * 0.4)
        let botR = min(bottomCornerRadius, (rect.width - topR * 2) * 0.5, rect.height * 0.6)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR, y: rect.minY + topR),
            control: CGPoint(x: rect.minX + topR, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX + topR, y: rect.maxY - botR))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR + botR, y: rect.maxY),
            control: CGPoint(x: rect.minX + topR, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topR - botR, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topR, y: rect.maxY - botR),
            control: CGPoint(x: rect.maxX - topR, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topR, y: rect.minY + topR))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - topR, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

/// Floating Dynamic Island capsule shape when topInset == 0 or capsule mode is selected.
public struct DynamicIslandShape: Shape {
    public var cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = 17) {
        self.cornerRadius = cornerRadius
    }

    public var animatableData: CGFloat {
        get { cornerRadius }
        set { cornerRadius = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let maxR = min(rect.width, rect.height) * 0.5
        let clamped = max(0, min(cornerRadius, maxR))
        return Path(roundedRect: rect, cornerRadius: clamped, style: .continuous)
    }
}

/// Type-erased wrapper switching smoothly between NotchShape and DynamicIslandShape.
public struct AdaptiveNotchShape: Shape {
    public let isDynamicIsland: Bool
    public var cornerRadius: CGFloat

    public init(isDynamicIsland: Bool, cornerRadius: CGFloat = 17) {
        self.isDynamicIsland = isDynamicIsland
        self.cornerRadius = cornerRadius
    }

    public var animatableData: CGFloat {
        get { cornerRadius }
        set { cornerRadius = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        if isDynamicIsland {
            return DynamicIslandShape(cornerRadius: cornerRadius).path(in: rect)
        } else {
            return NotchShape(topCornerRadius: 10, bottomCornerRadius: max(12, cornerRadius)).path(in: rect)
        }
    }
}
