import SwiftUI

public struct NotchAnimations: Sendable {
    public let expand: Animation
    public let collapse: Animation
    public let contentUpdate: Animation
    public let glowPulse: Animation
    public let transitionDelay: TimeInterval
    public let queuePacingDelay: TimeInterval

    public init(
        expand: Animation = .spring(response: 0.36, dampingFraction: 0.78, blendDuration: 0.1),
        collapse: Animation = .spring(response: 0.32, dampingFraction: 0.84, blendDuration: 0.08),
        contentUpdate: Animation = .spring(response: 0.28, dampingFraction: 0.82),
        glowPulse: Animation = .easeInOut(duration: 1.6),
        transitionDelay: TimeInterval = 0.08,
        queuePacingDelay: TimeInterval = 0.12
    ) {
        self.expand = expand
        self.collapse = collapse
        self.contentUpdate = contentUpdate
        self.glowPulse = glowPulse
        self.transitionDelay = transitionDelay
        self.queuePacingDelay = queuePacingDelay
    }

    public static let fluid = NotchAnimations()

    public static let snappy = NotchAnimations(
        expand: .spring(response: 0.26, dampingFraction: 0.82),
        collapse: .spring(response: 0.24, dampingFraction: 0.88),
        contentUpdate: .easeOut(duration: 0.2)
    )

    public static let reducedMotion = NotchAnimations(
        expand: .easeInOut(duration: 0.15),
        collapse: .easeInOut(duration: 0.15),
        contentUpdate: .linear(duration: 0.1),
        glowPulse: .linear(duration: 0.2)
    )
}
