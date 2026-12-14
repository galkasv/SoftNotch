import SwiftUI
import SoftNotchCore

struct ExpandedNotchView: View {
    @ObservedObject var container: AppContainer
    @ObservedObject var engine: NotchEngine
    @ObservedObject var settings: SettingsStore
    @ObservedObject var l10n: L10n
    let mediaState: NowPlayingState?
    let metrics: SystemMetricSnapshot
    let openSettingsAction: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            // Header Tab Strip
            HStack(spacing: 6) {
                ForEach(ExpandedDeckTab.allCases) { tab in
                    Button {
                        withAnimation(engine.animations.contentUpdate) {
                            engine.selectDeckTab(tab)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: icon(for: tab))
                                .font(.system(size: 10.5))
                            Text(l10n.tr("tab.\(tab.rawValue)"))
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            engine.selectedDeckTab == tab
                                ? settings.theme.accentColor.opacity(0.24)
                                : Color.white.opacity(0.06),
                            in: Capsule()
                        )
                        .foregroundStyle(engine.selectedDeckTab == tab ? .white : .white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button {
                    l10n.set(l10n.effective == .uk ? .en : .uk)
                } label: {
                    Text(l10n.effective == .uk ? "UA" : "EN")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .foregroundStyle(.white.opacity(0.8))
                }
                .buttonStyle(.plain)

                Button(action: openSettingsAction) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(5)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)

                Button {
                    engine.collapse()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(5)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(Color.white.opacity(0.10))

            // Active Tab Content
            Group {
                switch engine.selectedDeckTab {
                case .media:
                    MediaExpandedView(container: container, l10n: l10n, mediaState: mediaState)
                case .activities:
                    ActivitiesExpandedView(
                        container: container,
                        timerCtrl: container.timerController,
                        l10n: l10n,
                        snapshot: metrics
                    )
                case .tray:
                    TrayAndNotesExpandedView(
                        container: container,
                        fileTray: container.fileTray,
                        notes: container.quickNotes,
                        clipboard: container.clipboardStore,
                        l10n: l10n
                    )
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, engine.geometry.isDynamicIsland ? 12 : max(12, engine.geometry.hardwareNotchHeight * 0.45))
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func icon(for tab: ExpandedDeckTab) -> String {
        switch tab {
        case .media: return "music.note"
        case .activities: return "battery.75"
        case .tray: return "tray.and.arrow.down"
        }
    }
}
