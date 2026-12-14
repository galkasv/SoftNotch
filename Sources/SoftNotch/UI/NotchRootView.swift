import SwiftUI
import UniformTypeIdentifiers
import SoftNotchCore

struct NotchRootView: View {
    @ObservedObject var container: AppContainer
    @ObservedObject var engine: NotchEngine
    @ObservedObject var settings: SettingsStore
    @ObservedObject var l10n: L10n
    let openSettingsAction: () -> Void

    @State private var mediaState: NowPlayingState?
    @State private var metrics: SystemMetricSnapshot = SystemMetricSnapshot()
    @State private var isDropTargeted = false
    @State private var dragOffsetY: CGFloat = 0

    private let glowPadding: CGFloat = 28

    var body: some View {
        let size = currentSurfaceSize
        let isIsland = engine.geometry.isDynamicIsland
        let radius = currentCornerRadius
        let shape = AdaptiveNotchShape(isDynamicIsland: isIsland, cornerRadius: radius)
        let backdropGain = settings.haloBackdropAdaptive ? container.haloSampler.gain(atNormalizedX: 0.5) : 1.0

        ZStack(alignment: .top) {
            if engine.presentationState != .hidden {
                ZStack {
                    // Background fill
                    shape
                        .fill(surfaceFill)
                        .frame(width: size.width, height: size.height)
                        .shadow(color: .black.opacity(isIsland ? 0.38 : 0.28), radius: 14, y: 6)

                    // Perimeter Halo / Charging / Alert Glow + Subtle Border
                    NotchGlowView(
                        shape: shape,
                        size: size,
                        glowEffect: isDropTargeted ? .connectivity(.blue) : engine.activeTemporaryAlert?.glow,
                        systemAlert: engine.activeSystemAlert,
                        theme: settings.theme,
                        haloEnabled: settings.haloEnabled,
                        intensity: settings.haloIntensity,
                        backdropGain: backdropGain,
                        showOutline: settings.showOutline
                    )

                    // Foreground Content
                    Group {
                        switch engine.presentationState {
                        case .hidden:
                            EmptyView()
                        case .compact:
                            CompactNotchView(
                                activity: engine.activeLiveActivity,
                                mediaState: mediaState,
                                theme: settings.theme,
                                metrics: metrics,
                                isDynamicIsland: isIsland,
                                l10n: l10n
                            )
                        case .temporaryAlert:
                            if let alert = engine.activeTemporaryAlert {
                                TemporaryAlertView(alert: alert, l10n: l10n)
                            }
                        case .expanded:
                            ExpandedNotchView(
                                container: container,
                                engine: engine,
                                settings: settings,
                                l10n: l10n,
                                mediaState: mediaState,
                                metrics: metrics,
                                openSettingsAction: openSettingsAction
                            )
                        }
                    }
                    .frame(width: size.width, height: size.height)
                    .clipShape(shape)
                }
                .offset(y: dragOffsetY)
                .padding(.top, isIsland ? engine.geometry.topOffset : 0)
                .contentShape(shape)
                .onTapGesture {
                    if engine.presentationState == .expanded {
                        // Inner taps handled by buttons; tap on empty area collapses
                    } else {
                        engine.expand()
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { value in
                            if value.translation.height < 0 {
                                dragOffsetY = max(-26, value.translation.height * 0.45)
                            }
                        }
                        .onEnded { value in
                            withAnimation(engine.animations.collapse) {
                                dragOffsetY = 0
                            }
                            if value.translation.height < -24 || abs(value.translation.width) > 70 {
                                engine.handleSwipeDismiss()
                            } else if value.translation.height > 24 && engine.presentationState != .expanded {
                                engine.expand()
                            }
                        }
                )
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleFileDrop(providers)
                }
            }
        }
        .frame(
            width: size.width + glowPadding * 2,
            height: size.height + glowPadding + (isIsland ? engine.geometry.topOffset : 0),
            alignment: .top
        )
        .animation(engine.animations.expand, value: engine.presentationState)
        .animation(engine.animations.contentUpdate, value: engine.selectedDeckTab)
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { _ in
            mediaState = container.mediaStream.current
            metrics = container.metricsService.snapshot
        }
    }

    private var surfaceFill: AnyShapeStyle {
        switch settings.theme {
        case .obsidian:
            return AnyShapeStyle(Color.black)
        case .glass:
            return AnyShapeStyle(.ultraThinMaterial)
        case .neon:
            return AnyShapeStyle(Color(red: 0.04, green: 0.06, blue: 0.09))
        case .midnight:
            return AnyShapeStyle(Color(red: 0.05, green: 0.07, blue: 0.14))
        }
    }

    private var currentSurfaceSize: CGSize {
        let g = engine.geometry
        switch engine.presentationState {
        case .hidden:
            return CGSize(width: g.hardwareNotchWidth, height: 1)
        case .compact:
            let w = max(g.hardwareNotchWidth, CGFloat(settings.compactWidth))
            let h: CGFloat = g.isDynamicIsland ? 34 : max(34, g.hardwareNotchHeight)
            return CGSize(width: w, height: h)
        case .temporaryAlert:
            let w = max(g.hardwareNotchWidth + 90, CGFloat(settings.compactWidth) + 54)
            let h: CGFloat = g.isDynamicIsland ? 40 : max(40, g.hardwareNotchHeight + 6)
            return CGSize(width: w, height: h)
        case .expanded:
            let w = max(380, CGFloat(settings.expandedWidth))
            let h: CGFloat = {
                switch engine.selectedDeckTab {
                case .media: return 175
                case .activities: return 225
                case .tray: return 220
                }
            }()
            return CGSize(width: w, height: h)
        }
    }

    private var currentCornerRadius: CGFloat {
        switch engine.presentationState {
        case .expanded:
            return 24
        default:
            return CGFloat(settings.capsuleCornerRadius)
        }
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                guard let data = item as? Data,
                      let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                Task { @MainActor in
                    container.fileTray.add(urls: [url])
                    container.engine.expand(tab: .tray)
                }
            }
        }
        return accepted
    }
}
