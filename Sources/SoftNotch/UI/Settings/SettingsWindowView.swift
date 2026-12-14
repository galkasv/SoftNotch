import AppKit
import ApplicationServices
import ScreenCaptureKit
import SwiftUI
import SoftNotchCore

struct SettingsWindowView: View {
    @ObservedObject var container: AppContainer
    @ObservedObject var settings: SettingsStore
    @ObservedObject var l10n: L10n

    var body: some View {
        TabView {
            generalAndAppearanceTab
                .tabItem { Label(l10n.tr("settings.section.appearance"), systemImage: "macwindow") }

            glowAndAlertsTab
                .tabItem { Label(l10n.tr("settings.section.hud"), systemImage: "sparkles") }

            toolsAndPrivacyTab
                .tabItem { Label(l10n.tr("settings.section.privacy"), systemImage: "hand.raised.fill") }
        }
        .padding(18)
        .frame(width: 560, height: 470)
    }

    private var generalAndAppearanceTab: some View {
        Form {
            Section(l10n.tr("settings.section.general")) {
                Picker(l10n.tr("settings.language"), selection: Binding(
                    get: { l10n.mode },
                    set: { l10n.set($0) }
                )) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                Toggle(l10n.tr("settings.launchAtLogin"), isOn: $settings.launchAtLogin)
                Toggle(l10n.tr("settings.showMenuBarIcon"), isOn: $settings.showMenuBarIcon)
                Toggle(l10n.tr("settings.showOnLockScreen"), isOn: $settings.showOnLockScreen)
            }

            Section(l10n.tr("settings.section.appearance")) {
                Picker(l10n.tr("settings.surfaceMode"), selection: $settings.surfaceMode) {
                    Text(l10n.tr("settings.surfaceMode.auto")).tag(NotchSurfaceMode.automatic)
                    Text(l10n.tr("settings.surfaceMode.notch")).tag(NotchSurfaceMode.notch)
                    Text(l10n.tr("settings.surfaceMode.capsule")).tag(NotchSurfaceMode.dynamicIsland)
                }

                Picker(l10n.tr("settings.displayTarget"), selection: $settings.displayTarget) {
                    Text(l10n.tr("settings.displayTarget.builtIn")).tag(NotchDisplayTarget.builtInOrMain)
                    Text(l10n.tr("settings.displayTarget.active")).tag(NotchDisplayTarget.activeCursorScreen)
                }

                Picker(l10n.tr("settings.theme"), selection: $settings.theme) {
                    Text(l10n.tr("settings.theme.obsidian")).tag(NotchVisualTheme.obsidian)
                    Text(l10n.tr("settings.theme.glass")).tag(NotchVisualTheme.glass)
                    Text(l10n.tr("settings.theme.neon")).tag(NotchVisualTheme.neon)
                    Text(l10n.tr("settings.theme.midnight")).tag(NotchVisualTheme.midnight)
                }

                Toggle(l10n.tr("settings.showOutline"), isOn: $settings.showOutline)
                Toggle(l10n.tr("settings.hoverToExpand"), isOn: $settings.expandOnHover)

                HStack {
                    Text(l10n.tr("settings.compactWidth"))
                    Slider(value: $settings.compactWidth, in: 200...340, step: 2)
                    Text("\(Int(settings.compactWidth))px").monospacedDigit().frame(width: 48)
                }
                HStack {
                    Text(l10n.tr("settings.expandedWidth"))
                    Slider(value: $settings.expandedWidth, in: 400...620, step: 10)
                    Text("\(Int(settings.expandedWidth))px").monospacedDigit().frame(width: 48)
                }
                HStack {
                    Text(l10n.tr("settings.capsuleCornerRadius"))
                    Slider(value: $settings.capsuleCornerRadius, in: 10...22, step: 1)
                    Text("\(Int(settings.capsuleCornerRadius))px").monospacedDigit().frame(width: 48)
                }
                HStack {
                    Text(l10n.tr("settings.capsuleTopOffset"))
                    Slider(value: $settings.capsuleTopOffset, in: 4...28, step: 1)
                    Text("\(Int(settings.capsuleTopOffset))px").monospacedDigit().frame(width: 48)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var glowAndAlertsTab: some View {
        Form {
            Section(l10n.tr("settings.section.hud")) {
                Toggle(l10n.tr("settings.haloEnabled"), isOn: $settings.haloEnabled)
                Toggle(l10n.tr("settings.haloAdaptive"), isOn: $settings.haloBackdropAdaptive)
                HStack {
                    Text(l10n.tr("settings.haloIntensity"))
                    Slider(value: $settings.haloIntensity, in: 0.2...1.5, step: 0.05)
                    Text(String(format: "%.0f%%", settings.haloIntensity * 100))
                        .monospacedDigit().frame(width: 48)
                }
                Toggle(l10n.tr("settings.chargingGlow"), isOn: $settings.chargingGlowEnabled)
                Toggle(l10n.tr("settings.hudVolumeBrightness"), isOn: $settings.replaceSystemHUD)
            }

            Section(l10n.tr("settings.section.activities")) {
                Stepper(value: $settings.batteryThreshold, in: 5...50, step: 5) {
                    Toggle(isOn: $settings.batteryAlertEnabled) {
                        Text("\(l10n.tr("settings.alertsBattery")): \(settings.batteryThreshold)%")
                    }
                }
                Stepper(value: $settings.memoryThreshold, in: 50...98, step: 2) {
                    Toggle(isOn: $settings.memoryAlertEnabled) {
                        Text("\(l10n.tr("settings.alertsRAM")): \(settings.memoryThreshold)%")
                    }
                }
                Stepper(value: $settings.cpuThreshold, in: 50...98, step: 2) {
                    Toggle(isOn: $settings.cpuAlertEnabled) {
                        Text("\(l10n.tr("settings.alertsCPU")): \(settings.cpuThreshold)%")
                    }
                }
                Stepper(value: $settings.tempThreshold, in: 60...105, step: 2) {
                    Toggle(isOn: $settings.tempAlertEnabled) {
                        Text("\(l10n.tr("settings.alertsTemp")): \(settings.tempThreshold)°C")
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var toolsAndPrivacyTab: some View {
        Form {
            Section(l10n.tr("settings.section.tools")) {
                Toggle(l10n.tr("settings.lyricsEnabled"), isOn: $settings.lyricsEnabled)
                Toggle(l10n.tr("settings.clipboardEnabled"), isOn: $settings.clipboardHistoryEnabled)
                Toggle(l10n.tr("tools.downloads"), isOn: $settings.downloadsMonitorEnabled)
                Toggle(l10n.tr("perm.calendarShort"), isOn: $settings.calendarEnabled)
            }

            Section(l10n.tr("settings.section.privacy")) {
                PermissionRow(
                    title: l10n.tr("settings.permAccessibility"),
                    granted: AXIsProcessTrusted(),
                    l10n: l10n
                ) {
                    container.hardwareHUD.requestAccessibilityPermission()
                }

                PermissionRow(
                    title: l10n.tr("settings.permScreenCapture"),
                    granted: CGPreflightScreenCaptureAccess(),
                    l10n: l10n
                ) {
                    CGRequestScreenCaptureAccess()
                }

                PermissionRow(
                    title: l10n.tr("settings.permCalendar"),
                    granted: container.calendarService.hasAccess,
                    l10n: l10n
                ) {
                    container.calendarService.requestAccess()
                }

                Text(l10n.tr("settings.privacyNote"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct PermissionRow: View {
    let title: String
    let granted: Bool
    @ObservedObject var l10n: L10n
    let action: () -> Void

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            if granted {
                Label(l10n.tr("settings.granted"), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
            } else {
                Button(l10n.tr("settings.request"), action: action)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }
}
