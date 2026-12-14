import SwiftUI
import SoftNotchCore

struct TemporaryAlertView: View {
    let alert: TemporaryAlertItem
    @ObservedObject var l10n: L10n

    var body: some View {
        HStack(spacing: 10) {
            leadingIcon
                .frame(width: 24, height: 24)

            titleAndDetail

            Spacer(minLength: 4)

            trailingIndicator
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var leadingIcon: some View {
        switch alert.kind {
        case .volume(let level, let muted):
            Image(systemName: muted ? "speaker.slash.fill" : (level < 0.35 ? "speaker.wave.1.fill" : "speaker.wave.3.fill"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(muted ? .gray : Color(red: 0.28, green: 0.82, blue: 1.0))
        case .brightness:
            Image(systemName: "sun.max.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.28))
        case .chargingStarted:
            Image(systemName: "bolt.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color(red: 0.24, green: 0.92, blue: 0.56))
        case .batteryFull:
            Image(systemName: "battery.100.bolt")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.green)
        case .systemAlert(let kind, _):
            Image(systemName: symbol(for: kind))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(kind.glowColor)
        case .wifi(let connected, _):
            Image(systemName: connected ? "wifi" : "wifi.slash")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(connected ? .cyan : .orange)
        case .bluetooth:
            Image(systemName: "airpodspro")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.blue)
        case .vpn(let connected, _):
            Image(systemName: connected ? "lock.shield.fill" : "lock.shield")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(connected ? .green : .gray)
        case .externalDrive:
            Image(systemName: "externaldrive.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.cyan)
        case .notification(_, _, let symbol):
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    @ViewBuilder
    private var titleAndDetail: some View {
        switch alert.kind {
        case .volume(_, let muted):
            Text(muted ? l10n.tr("hud.muted") : l10n.tr("hud.volume"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
        case .brightness:
            Text(l10n.tr("hud.brightness"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
        case .chargingStarted:
            Text(l10n.tr("hud.charging"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
        case .batteryFull:
            Text(l10n.tr("hud.batteryFull"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
        case .systemAlert(let kind, _):
            Text(label(for: kind))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        case .wifi(let connected, let name):
            Text(connected ? (name ?? l10n.tr("hud.wifiConnected")) : l10n.tr("hud.wifiDisconnected"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        case .bluetooth(let name, _):
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        case .vpn(let connected, let name):
            Text("\(name): \(connected ? "ON" : "OFF")")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        case .externalDrive(let volume):
            Text(volume)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        case .notification(let title, _, _):
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var trailingIndicator: some View {
        switch alert.kind {
        case .volume(let level, let muted):
            HStack(spacing: 6) {
                LevelBar(value: muted ? 0 : level, color: Color(red: 0.28, green: 0.82, blue: 1.0))
                Text("\(Int((muted ? 0 : level * 100).rounded()))%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
        case .brightness(let level):
            HStack(spacing: 6) {
                LevelBar(value: level, color: Color(red: 1.0, green: 0.72, blue: 0.28))
                Text("\(Int((level * 100).rounded()))%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
        case .chargingStarted(let pct):
            if let pct {
                Text("\(pct)%")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.24, green: 0.92, blue: 0.56))
            }
        case .batteryFull:
            Text("100%")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.green)
        case .systemAlert(let kind, let valueText):
            Text(valueText)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(kind.glowColor)
        default:
            EmptyView()
        }
    }

    private func symbol(for kind: NotchAlertKind) -> String {
        switch kind {
        case .off: return "info.circle"
        case .battery: return "battery.25"
        case .temperature: return "thermometer.high"
        case .memory: return "memorychip"
        case .cpu: return "cpu"
        }
    }

    private func label(for kind: NotchAlertKind) -> String {
        switch kind {
        case .off: return ""
        case .battery: return l10n.tr("hud.batteryLow")
        case .temperature: return l10n.tr("hud.tempAlert")
        case .memory: return l10n.tr("hud.ramAlert")
        case .cpu: return l10n.tr("hud.cpuAlert")
        }
    }
}

private struct LevelBar: View {
    let value: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                Capsule()
                    .fill(color)
                    .frame(width: max(0, geo.size.width * min(1, max(0, value))))
            }
        }
        .frame(width: 68, height: 5)
    }
}
