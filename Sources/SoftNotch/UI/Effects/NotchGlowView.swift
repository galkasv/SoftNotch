import SwiftUI
import SoftNotchCore

/// Renders charging sweep/pulse, alert perimeter glow, and brightness/volume halo
/// with backdrop-aware contrast gain from HaloBackdropSampler.
struct NotchGlowView: View {
    let shape: AdaptiveNotchShape
    let size: CGSize
    let glowEffect: GlowEffectStyle?
    let systemAlert: NotchAlertKind
    let theme: NotchVisualTheme
    let haloEnabled: Bool
    let intensity: Double
    let backdropGain: Double
    let showOutline: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let effectiveColor = resolvedGlowColor
        let activeOpacity = resolvedOpacity * min(1.7, max(1.0, backdropGain)) * intensity

        ZStack {
            if haloEnabled, let effectiveColor, activeOpacity > 0.01 {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !needsContinuousAnimation)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    let breath = needsContinuousAnimation ? (0.72 + 0.28 * sin(time * 2.4)) : 1.0
                    let sweepAngle = Angle.degrees((time * 150).truncatingRemainder(dividingBy: 360))

                    ZStack {
                        // Outer soft Gaussian halo
                        shape
                            .stroke(effectiveColor.opacity(0.55 * activeOpacity * breath), lineWidth: 7)
                            .blur(radius: 9)

                        // Crisp inner rim highlight
                        shape
                            .stroke(effectiveColor.opacity(0.85 * activeOpacity * breath), lineWidth: 2.0)
                            .blur(radius: 1.2)

                        // Travelling charging / alert sweep
                        if case .chargingPulse = glowEffect {
                            shape
                                .stroke(
                                    AngularGradient(
                                        gradient: Gradient(colors: [
                                            .clear,
                                            Color(red: 0.24, green: 0.92, blue: 0.56).opacity(0.95),
                                            Color(red: 0.55, green: 1.0, blue: 0.80),
                                            .clear
                                        ]),
                                        center: .center,
                                        angle: sweepAngle
                                    ),
                                    lineWidth: 2.6
                                )
                                .blur(radius: 1.5)
                        }
                    }
                    .frame(width: size.width, height: size.height)
                }
            }

            if showOutline {
                shape
                    .stroke(outlineColor, lineWidth: 1.0)
                    .frame(width: size.width, height: size.height)
            }
        }
        .allowsHitTesting(false)
    }

    private var needsContinuousAnimation: Bool {
        if case .chargingPulse = glowEffect { return true }
        if systemAlert != .off { return true }
        return false
    }

    private var outlineColor: Color {
        if let c = resolvedGlowColor, haloEnabled {
            return c.opacity(0.55)
        }
        return theme.strokeColor
    }

    private var resolvedGlowColor: Color? {
        if let glowEffect {
            switch glowEffect {
            case .volume(_, let muted):
                return muted ? Color.gray : Color(red: 0.28, green: 0.82, blue: 1.0)
            case .brightness:
                return Color(red: 1.0, green: 0.72, blue: 0.28)
            case .chargingPulse:
                return Color(red: 0.22, green: 0.90, blue: 0.56)
            case .alert(let kind):
                return kind.glowColor
            case .connectivity(let color):
                return color
            }
        }
        if systemAlert != .off {
            return systemAlert.glowColor
        }
        if theme == .neon {
            return theme.accentColor
        }
        return nil
    }

    private var resolvedOpacity: Double {
        if let glowEffect {
            switch glowEffect {
            case .volume(let level, let muted):
                return muted ? 0.35 : (0.35 + 0.55 * level)
            case .brightness(let level):
                return 0.35 + 0.55 * level
            case .chargingPulse:
                return 0.95
            case .alert:
                return 0.85
            case .connectivity:
                return 0.75
            }
        }
        if systemAlert != .off {
            return 0.55
        }
        if theme == .neon {
            return 0.42
        }
        return 0.0
    }
}
