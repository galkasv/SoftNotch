import SwiftUI
import SoftNotchCore

struct AudioVisualizerView: View {
    let isPlaying: Bool
    let barColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let phases: [Double] = [0.0, 1.3, 2.5, 0.7, 1.9]
    private let speeds: [Double] = [6.2, 7.8, 5.4, 8.3, 6.7]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !isPlaying || reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2.2) {
                ForEach(0..<5, id: \.self) { idx in
                    let level: CGFloat = isPlaying && !reduceMotion
                        ? CGFloat(0.28 + 0.72 * ((sin(t * speeds[idx] + phases[idx]) + 1.0) * 0.5))
                        : (isPlaying ? 0.65 : 0.25)
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(barColor)
                        .frame(width: 2.4, height: max(4, 15 * level))
                }
            }
            .frame(height: 16)
        }
    }
}

/// Default compact appearance closely matching DynamicNotch Compact:
/// pure black pill/notch, album artwork or status icon on the left, visualizer or live counter on the right.
struct CompactNotchView: View {
    let activity: LiveActivityItem?
    let mediaState: NowPlayingState?
    let theme: NotchVisualTheme
    let metrics: SystemMetricSnapshot
    let isDynamicIsland: Bool
    @ObservedObject var l10n: L10n

    var body: some View {
        HStack(spacing: 0) {
            leadingView
                .frame(width: 26, height: 26)
                .padding(.leading, isDynamicIsland ? 8 : 12)

            Spacer(minLength: 8)

            trailingView
                .padding(.trailing, isDynamicIsland ? 10 : 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var leadingView: some View {
        if let activity {
            switch activity.kind {
            case .timer:
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.orange)
            case .downloads:
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.cyan)
            case .airDrop:
                Image(systemName: "airplayaudio")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.blue)
            case .focus(_, let symbol):
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.purple)
            case .calendar:
                Image(systemName: "calendar")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.red)
            case .nowPlaying:
                if let artwork = mediaState?.artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 22, height: 22)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 22, height: 22)
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.85))
                        )
                }
            }
        } else {
            // Subtle idle mark when no activity is active
            Circle()
                .fill(metrics.isCharging ? Color.green : theme.accentColor.opacity(0.75))
                .frame(width: 7, height: 7)
        }
    }

    @ViewBuilder
    private var trailingView: some View {
        if let activity {
            switch activity.kind {
            case .timer(let remaining, _, _, _):
                Text(formatClock(remaining))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.orange)
            case .downloads(let count, _, _):
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.cyan)
            case .airDrop(let count):
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.blue)
            case .focus(let name, _):
                Text(name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.purple)
                    .lineLimit(1)
            case .calendar(_, let mins):
                Text("\(mins)m")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            case .nowPlaying(_, _, let isPlaying, _, _, _):
                let barColor: Color = mediaState?.accentColor.map { Color(nsColor: $0) } ?? theme.accentColor
                AudioVisualizerView(isPlaying: isPlaying, barColor: barColor)
            }
        } else if let battery = metrics.batteryPercent {
            HStack(spacing: 4) {
                if metrics.isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.green)
                }
                Text("\(battery)%")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.88))
                if let timeText = SystemMetricsService.formatBatteryDuration(
                    minutes: metrics.batteryTimeRemainingMinutes,
                    l10n: l10n
                ) {
                    Text("· \(timeText)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.58))
                }
            }
        } else {
            Image(systemName: "cpu")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private func formatClock(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let m = total / 60
        let s = total % 60
        return String(format: "%02d:%02d", m, s)
    }
}
