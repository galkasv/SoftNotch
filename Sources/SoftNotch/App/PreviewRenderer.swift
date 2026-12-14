import AppKit
import SwiftUI
import SoftNotchCore

@MainActor
enum PreviewRenderer {
    static func renderAll(to directoryPath: String) {
        let dir = URL(fileURLWithPath: directoryPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let l10n = L10n(defaults: UserDefaults(suiteName: "SoftNotch.preview.\(UUID().uuidString)")!)
        l10n.set(.uk)

        let artwork = makeArtwork()

        // 1. Compact Dynamic Island (Hero)
        let compactView = wallpaperCanvas(width: 680, height: 150) {
            previewShell(
                size: CGSize(width: 256, height: 34),
                isIsland: true,
                radius: 17,
                glow: nil,
                systemAlert: .off,
                theme: .obsidian
            ) {
                CompactNotchView(
                    activity: LiveActivityItem(
                        id: "now-playing",
                        priority: .nowPlaying,
                        kind: .nowPlaying(title: "Blinding Lights", artist: "The Weeknd", isPlaying: true, duration: 200, elapsed: 48, sourceBundleID: nil)
                    ),
                    mediaState: NowPlayingState(
                        title: "Blinding Lights",
                        artist: "The Weeknd",
                        duration: 200,
                        elapsed: 48,
                        isPlaying: true,
                        artwork: artwork,
                        accentColor: NSColor(srgbRed: 0.91, green: 0.80, blue: 0.56, alpha: 1)
                    ),
                    theme: .obsidian,
                    metrics: SystemMetricSnapshot(batteryPercent: 84, batteryTimeRemainingMinutes: 222, isCharging: false),
                    isDynamicIsland: true,
                    l10n: l10n
                )
            }
        }
        save(compactView, to: dir.appendingPathComponent("01-compact-capsule.png"))

        // 2. Charging Pulse Glow
        let chargingAlert = TemporaryAlertItem(
            id: "charging",
            kind: .chargingStarted(batteryPercent: 84),
            duration: 2.5,
            glow: .chargingPulse
        )
        let chargingView = wallpaperCanvas(width: 680, height: 160) {
            previewShell(
                size: CGSize(width: 310, height: 42),
                isIsland: true,
                radius: 20,
                glow: .chargingPulse,
                systemAlert: .off,
                theme: .obsidian
            ) {
                TemporaryAlertView(alert: chargingAlert, l10n: l10n)
            }
        }
        save(chargingView, to: dir.appendingPathComponent("02-charging-pulse.png"))

        // 3. Brightness & Volume HUD
        let brightAlert = TemporaryAlertItem(id: "b", kind: .brightness(level: 0.78), duration: 1.5, glow: .brightness(level: 0.78))
        let volAlert = TemporaryAlertItem(id: "v", kind: .volume(level: 0.65, muted: false), duration: 1.5, glow: .volume(level: 0.65, muted: false))
        let hudPair = wallpaperCanvas(width: 780, height: 150) {
            HStack(spacing: 28) {
                previewShell(size: CGSize(width: 310, height: 40), isIsland: true, radius: 19, glow: brightAlert.glow, systemAlert: .off, theme: .obsidian) {
                    TemporaryAlertView(alert: brightAlert, l10n: l10n)
                }
                previewShell(size: CGSize(width: 310, height: 40), isIsland: true, radius: 19, glow: volAlert.glow, systemAlert: .off, theme: .obsidian) {
                    TemporaryAlertView(alert: volAlert, l10n: l10n)
                }
            }
        }
        save(hudPair, to: dir.appendingPathComponent("03-hud-levels.png"))

        // 4. System Alert Glows (Battery, Temp, RAM, CPU)
        let battAlert = TemporaryAlertItem(id: "a1", kind: .systemAlert(kind: .battery, valueText: "12%"), duration: 2.5, glow: .alert(.battery))
        let tempAlert = TemporaryAlertItem(id: "a2", kind: .systemAlert(kind: .temperature, valueText: "91°C"), duration: 2.5, glow: .alert(.temperature))
        let ramAlert = TemporaryAlertItem(id: "a3", kind: .systemAlert(kind: .memory, valueText: "92%"), duration: 2.5, glow: .alert(.memory))
        let cpuAlert = TemporaryAlertItem(id: "a4", kind: .systemAlert(kind: .cpu, valueText: "95%"), duration: 2.5, glow: .alert(.cpu))
        let alertsGrid = wallpaperCanvas(width: 780, height: 220) {
            VStack(spacing: 20) {
                HStack(spacing: 24) {
                    previewShell(size: CGSize(width: 310, height: 40), isIsland: true, radius: 19, glow: battAlert.glow, systemAlert: .battery, theme: .obsidian) {
                        TemporaryAlertView(alert: battAlert, l10n: l10n)
                    }
                    previewShell(size: CGSize(width: 310, height: 40), isIsland: true, radius: 19, glow: tempAlert.glow, systemAlert: .temperature, theme: .obsidian) {
                        TemporaryAlertView(alert: tempAlert, l10n: l10n)
                    }
                }
                HStack(spacing: 24) {
                    previewShell(size: CGSize(width: 310, height: 40), isIsland: true, radius: 19, glow: ramAlert.glow, systemAlert: .memory, theme: .obsidian) {
                        TemporaryAlertView(alert: ramAlert, l10n: l10n)
                    }
                    previewShell(size: CGSize(width: 310, height: 40), isIsland: true, radius: 19, glow: cpuAlert.glow, systemAlert: .cpu, theme: .obsidian) {
                        TemporaryAlertView(alert: cpuAlert, l10n: l10n)
                    }
                }
            }
        }
        save(alertsGrid, to: dir.appendingPathComponent("04-system-alerts.png"))

        // 5. Expanded Battery & Events Tab (Ukrainian UI)
        let suite = "SoftNotch.preview.container.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let container = AppContainer(defaults: defaults, isRunningTests: true)
        container.l10n.set(.uk)
        container.engine.selectDeckTab(.activities)
        container.engine.expand(tab: .activities)
        container.timerController.start(minutes: 15, label: "Focus")

        let expandedBattery = wallpaperCanvas(width: 680, height: 320) {
            previewShell(size: CGSize(width: 460, height: 225), isIsland: true, radius: 24, glow: nil, systemAlert: .off, theme: .obsidian) {
                ExpandedNotchView(
                    container: container,
                    engine: container.engine,
                    settings: container.settings,
                    l10n: container.l10n,
                    mediaState: nil,
                    metrics: SystemMetricSnapshot(
                        cpuPercent: 18,
                        ramUsedGB: 9.2,
                        ramTotalGB: 16,
                        temperatureCelsius: 54,
                        batteryPercent: 84,
                        batteryTimeRemainingMinutes: 222,
                        isCharging: false
                    ),
                    openSettingsAction: {}
                )
            }
        }
        save(expandedBattery, to: dir.appendingPathComponent("05-expanded-battery-uk.png"))

        // 6. Expanded Media Tab
        container.engine.selectDeckTab(.media)
        let expandedMedia = wallpaperCanvas(width: 680, height: 270) {
            previewShell(size: CGSize(width: 460, height: 175), isIsland: true, radius: 24, glow: nil, systemAlert: .off, theme: .obsidian) {
                ExpandedNotchView(
                    container: container,
                    engine: container.engine,
                    settings: container.settings,
                    l10n: container.l10n,
                    mediaState: NowPlayingState(
                        title: "Blinding Lights",
                        artist: "The Weeknd",
                        duration: 200,
                        elapsed: 74,
                        isPlaying: true,
                        artwork: artwork,
                        accentColor: NSColor(srgbRed: 0.91, green: 0.80, blue: 0.56, alpha: 1)
                    ),
                    metrics: SystemMetricSnapshot(batteryPercent: 84, batteryTimeRemainingMinutes: 222, isCharging: false),
                    openSettingsAction: {}
                )
            }
        }
        save(expandedMedia, to: dir.appendingPathComponent("06-expanded-media-uk.png"))

        container.timerController.stop()
        defaults.removePersistentDomain(forName: suite)

        print("Rendered 6 previews to \(dir.path)")
    }

    @ViewBuilder
    private static func wallpaperCanvas<Content: View>(width: CGFloat, height: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.48, green: 0.44, blue: 0.42),
                    Color(red: 0.72, green: 0.61, blue: 0.55),
                    Color(red: 0.56, green: 0.52, blue: 0.53)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            content()
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder
    private static func previewShell<Content: View>(
        size: CGSize,
        isIsland: Bool,
        radius: CGFloat,
        glow: GlowEffectStyle?,
        systemAlert: NotchAlertKind,
        theme: NotchVisualTheme,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let shape = AdaptiveNotchShape(isDynamicIsland: isIsland, cornerRadius: radius)
        ZStack {
            shape
                .fill(Color.black)
                .frame(width: size.width, height: size.height)
                .shadow(color: .black.opacity(0.38), radius: 14, y: 6)

            NotchGlowView(
                shape: shape,
                size: size,
                glowEffect: glow,
                systemAlert: systemAlert,
                theme: theme,
                haloEnabled: true,
                intensity: 1.0,
                backdropGain: 1.25,
                showOutline: true
            )

            content()
                .frame(width: size.width, height: size.height)
                .clipShape(shape)
        }
    }

    private static func save<V: View>(_ view: V, to url: URL) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        guard let cg = renderer.cgImage else { return }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }

    private static func makeArtwork() -> NSImage {
        let size = NSSize(width: 64, height: 64)
        let img = NSImage(size: size)
        img.lockFocus()
        let grad = NSGradient(colors: [
            NSColor(srgbRed: 0.78, green: 0.24, blue: 0.16, alpha: 1),
            NSColor(srgbRed: 0.92, green: 0.65, blue: 0.30, alpha: 1),
            NSColor(srgbRed: 0.14, green: 0.10, blue: 0.12, alpha: 1)
        ])
        grad?.draw(in: NSRect(origin: .zero, size: size), angle: 45)
        let noteAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 28, weight: .bold),
            .foregroundColor: NSColor.white.withAlphaComponent(0.9)
        ]
        ("♫" as NSString).draw(at: NSPoint(x: 18, y: 15), withAttributes: noteAttrs)
        img.unlockFocus()
        return img
    }
}
