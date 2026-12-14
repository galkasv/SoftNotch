import AppKit
import SwiftUI
import SoftNotchCore

/// Expanded tab for Battery (charge % + time remaining + charging status), Timer, Calendar, and Downloads.
struct ActivitiesExpandedView: View {
    @ObservedObject var container: AppContainer
    @ObservedObject var timerCtrl: NotchTimerController
    @ObservedObject var l10n: L10n
    let snapshot: SystemMetricSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Battery Card (Percentage & Remaining Time)
            HStack(spacing: 12) {
                Image(systemName: batterySymbol)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(batteryTint)
                    .frame(width: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.tr("metric.battery"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(snapshot.batteryPercent.map { "\($0)%" } ?? "AC")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        if let timeText = SystemMetricsService.formatBatteryDuration(
                            minutes: snapshot.batteryTimeRemainingMinutes,
                            l10n: l10n
                        ) {
                            Text(timeText)
                                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.75))
                        } else if snapshot.batteryPercent != nil {
                            Text(snapshot.isCharging ? l10n.tr("hud.charging") : l10n.tr("metric.batteryCalculating"))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                }

                Spacer()

                if snapshot.isCharging {
                    Label(l10n.tr("hud.charging"), systemImage: "bolt.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.24), in: Capsule())
                        .foregroundStyle(.green)
                }
            }
            .padding(10)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Timer & Calendar Row
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    Label(l10n.tr("tools.timer"), systemImage: "timer")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.orange)

                    if timerCtrl.isActive {
                        HStack {
                            Text(formatClock(timerCtrl.remainingSeconds))
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                            Spacer()
                            Button(timerCtrl.isRunning ? "⏸" : "▶") { timerCtrl.togglePause() }
                                .buttonStyle(.plain)
                            Button("✕") { timerCtrl.stop() }
                                .buttonStyle(.plain)
                        }
                    } else {
                        HStack(spacing: 4) {
                            ForEach([1, 5, 15, 25], id: \.self) { mins in
                                Button("\(mins)m") {
                                    timerCtrl.start(minutes: Double(mins))
                                }
                                .font(.system(size: 10.5, weight: .semibold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.1), in: Capsule())
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .foregroundStyle(.white)
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))

                VStack(alignment: .leading, spacing: 5) {
                    Label(l10n.tr("tools.calendar"), systemImage: "calendar")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.red)

                    if container.calendarService.hasAccess {
                        Text(container.calendarService.nextEventTitle ?? l10n.tr("tools.calendarNone"))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(2)
                    } else {
                        Button(l10n.tr("tools.calendarNoAccess")) {
                            container.calendarService.requestAccess()
                        }
                        .font(.system(size: 10.5))
                        .buttonStyle(.plain)
                        .foregroundStyle(.cyan)
                    }
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
            }

            if container.downloadsMonitor.activeCount > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(.cyan)
                    Text("\(l10n.tr("tools.downloads")): \(container.downloadsMonitor.latestFileName) (\(container.downloadsMonitor.activeCount))")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var batterySymbol: String {
        if snapshot.isCharging { return "battery.100.bolt" }
        guard let pct = snapshot.batteryPercent else { return "powerplug.fill" }
        switch pct {
        case 76...100: return "battery.100"
        case 51...75: return "battery.75"
        case 26...50: return "battery.50"
        default: return "battery.25"
        }
    }

    private var batteryTint: Color {
        if snapshot.isCharging { return .green }
        if let pct = snapshot.batteryPercent, pct <= container.settings.batteryThreshold {
            return .red
        }
        return .white
    }

    private func formatClock(_ s: TimeInterval) -> String {
        let total = Int(max(0, s))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

/// Expanded tab for File Tray & AirDrop, Quick Notes, and opt-in RAM Clipboard History.
struct TrayAndNotesExpandedView: View {
    @ObservedObject var container: AppContainer
    @ObservedObject var fileTray: FileTrayStore
    @ObservedObject var notes: QuickNotesStore
    @ObservedObject var clipboard: ClipboardStore
    @ObservedObject var l10n: L10n

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            // File Tray & AirDrop
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label(l10n.tr("deck.shelf"), systemImage: "tray.and.arrow.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    if !fileTray.urls.isEmpty {
                        Button {
                            fileTray.sendViaAirDrop()
                        } label: {
                            Label(l10n.tr("deck.airdrop"), systemImage: "airplayaudio")
                                .font(.system(size: 10.5, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.blue.opacity(0.35), in: Capsule())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        Button(l10n.tr("deck.clearShelf")) {
                            fileTray.clear()
                        }
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.6))
                        .buttonStyle(.plain)
                    }
                }

                if fileTray.urls.isEmpty {
                    Text(l10n.tr("deck.dropHint"))
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        )
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(fileTray.urls, id: \.self) { url in
                                HStack(spacing: 4) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                        .resizable()
                                        .frame(width: 16, height: 16)
                                    Text(url.lastPathComponent)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Button {
                                        fileTray.remove(url)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 10))
                                            .foregroundStyle(.white.opacity(0.5))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.08), in: Capsule())
                                .onTapGesture {
                                    NSWorkspace.shared.activateFileViewerSelecting([url])
                                }
                            }
                        }
                    }
                }
            }

            // Quick Notes
            VStack(alignment: .leading, spacing: 3) {
                Label(l10n.tr("tools.notes"), systemImage: "note.text")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.yellow)
                TextEditor(text: $notes.text)
                    .font(.system(size: 11.5))
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(.white)
                    .frame(height: 46)
                    .padding(4)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
            }

            // RAM-only Clipboard (opt-in)
            if container.settings.clipboardHistoryEnabled {
                HStack {
                    Label(l10n.tr("tools.clipboard"), systemImage: "doc.on.clipboard")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Button(l10n.tr("tools.clipboardClear")) {
                        clipboard.clear()
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.55))
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(clipboard.items.prefix(8)) { entry in
                            Button {
                                clipboard.restore(entry)
                            } label: {
                                Text(entry.preview)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .lineLimit(1)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.08), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}
