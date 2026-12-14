import AppKit
import Combine
import SwiftUI
import SoftNotchCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let container = AppContainer()
    private var panelWindow: OverlayPanelWindow?
    private var settingsWindow: NSWindow?
    private var statusItem: NSStatusItem?

    private var hoverWorkItem: DispatchWorkItem?
    private var collapseWorkItem: DispatchWorkItem?
    private var outsideClickMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var lockObservers: [NSObjectProtocol] = []
    private var cancellables = Set<AnyCancellable>()
    private var backdropTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupOverlayWindow()
        setupMenuBar()
        setupObservers()
        bindReactiveUpdates()

        container.startServices()
        recomputeGeometryAndFrame()
        panelWindow?.orderFrontRegardless()
    }

    func applicationWillTerminate(_ notification: Notification) {
        container.stopServices()
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
        }
        backdropTimer?.invalidate()
    }

    // MARK: - Window Setup

    private func setupOverlayWindow() {
        let panel = OverlayPanelWindow()
        let rootView = NotchRootView(
            container: container,
            engine: container.engine,
            settings: container.settings,
            l10n: container.l10n,
            openSettingsAction: { [weak self] in self?.openSettings() }
        )

        let hosting = NotchHostingView(rootView: rootView)
        hosting.onHoverChange = { [weak self] inside in
            self?.handleHover(inside: inside)
        }
        hosting.onScrollDismiss = { [weak self] in
            self?.container.engine.handleSwipeDismiss()
        }
        panel.contentView = hosting
        self.panelWindow = panel
    }

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "SoftNotch")
        item.isVisible = container.settings.showMenuBarIcon
        item.menu = buildStatusMenu()
        self.statusItem = item
    }

    private func buildStatusMenu() -> NSMenu {
        let l10n = container.l10n
        let menu = NSMenu()

        let toggleTitle = container.engine.presentationState == .expanded
            ? l10n.tr("menu.collapsePanel")
            : l10n.tr("menu.openPanel")
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(togglePanel), keyEquivalent: "n")
        toggleItem.target = self
        menu.addItem(toggleItem)

        if container.engine.canRestoreDismissed {
            let restoreItem = NSMenuItem(title: l10n.tr("menu.restoreActivity"), action: #selector(restoreDismissed), keyEquivalent: "")
            restoreItem.target = self
            menu.addItem(restoreItem)
        }

        let demoItem = NSMenuItem(title: l10n.tr("menu.demoAlert"), action: #selector(runDemoGlow), keyEquivalent: "")
        demoItem.target = self
        menu.addItem(demoItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: l10n.tr("menu.settings"), action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: l10n.tr("menu.quit"), action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        return menu
    }

    // MARK: - Observers & Bindings

    private func setupObservers() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.recomputeGeometryAndFrame() }
        }

        let dnc = DistributedNotificationCenter.default()
        let locked = dnc.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.panelWindow?.updateLockScreenElevation(isLocked: self.container.settings.showOnLockScreen)
            }
        }
        let unlocked = dnc.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.panelWindow?.updateLockScreenElevation(isLocked: false)
            }
        }
        lockObservers.append(contentsOf: [locked, unlocked])

        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self,
                      self.container.engine.presentationState == .expanded,
                      let panel = self.panelWindow else { return }
                if !panel.frame.contains(NSEvent.mouseLocation) {
                    self.container.engine.collapse()
                }
            }
        }

        // Periodic backdrop sampling when adaptive halo is active
        backdropTimer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.sampleBackdropIfNeeded()
            }
        }
        backdropTimer?.tolerance = 0.4
        if let backdropTimer {
            RunLoop.main.add(backdropTimer, forMode: .common)
        }
    }

    private func bindReactiveUpdates() {
        container.engine.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.updateOverlayFrame()
                    self?.statusItem?.menu = self?.buildStatusMenu()
                }
            }
            .store(in: &cancellables)

        container.settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.statusItem?.isVisible = self.container.settings.showMenuBarIcon
                    self.recomputeGeometryAndFrame()
                }
            }
            .store(in: &cancellables)

        container.l10n.$effective
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.statusItem?.menu = self?.buildStatusMenu()
                self?.settingsWindow?.title = self?.container.l10n.tr("settings.title") ?? "SoftNotch"
            }
            .store(in: &cancellables)
    }

    // MARK: - Geometry & Hover

    private func recomputeGeometryAndFrame() {
        guard let screen = NotchGeometry.selectScreen(target: container.settings.displayTarget) else { return }
        let input = ScreenMetricsInput.from(screen: screen)
        let geometry = NotchGeometry.compute(
            input: input,
            surfaceMode: container.settings.surfaceMode,
            capsuleTopOffset: CGFloat(container.settings.capsuleTopOffset)
        )
        container.engine.updateGeometry(geometry)
        updateOverlayFrame()
    }

    private func updateOverlayFrame() {
        guard let panel = panelWindow else { return }
        let g = container.engine.geometry
        let s = container.settings

        let contentSize: CGSize
        switch container.engine.presentationState {
        case .hidden:
            contentSize = CGSize(width: g.hardwareNotchWidth, height: 1)
        case .compact:
            contentSize = CGSize(width: max(g.hardwareNotchWidth, CGFloat(s.compactWidth)), height: g.isDynamicIsland ? 34 : max(34, g.hardwareNotchHeight))
        case .temporaryAlert:
            contentSize = CGSize(width: max(g.hardwareNotchWidth + 90, CGFloat(s.compactWidth) + 54), height: g.isDynamicIsland ? 40 : max(40, g.hardwareNotchHeight + 6))
        case .expanded:
            let h: CGFloat = {
                switch container.engine.selectedDeckTab {
                case .media: return 175
                case .activities: return 225
                case .tray: return 220
                }
            }()
            contentSize = CGSize(width: max(380, CGFloat(s.expandedWidth)), height: h)
        }

        let targetFrame = g.overlayWindowFrame(contentSize: contentSize, glowPadding: 28)
        if panel.frame != targetFrame {
            panel.setFrame(targetFrame, display: true)
        }
    }

    private func handleHover(inside: Bool) {
        guard container.settings.expandOnHover else { return }
        hoverWorkItem?.cancel()
        collapseWorkItem?.cancel()

        if inside {
            guard container.engine.presentationState == .compact else { return }
            let work = DispatchWorkItem { [weak self] in
                self?.container.engine.expand()
            }
            hoverWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24, execute: work)
        } else {
            guard container.engine.presentationState == .expanded else { return }
            let work = DispatchWorkItem { [weak self] in
                guard let self, let panel = self.panelWindow else { return }
                if !panel.frame.contains(NSEvent.mouseLocation) {
                    self.container.engine.collapse()
                }
            }
            collapseWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
        }
    }

    private func sampleBackdropIfNeeded() {
        guard container.settings.haloEnabled,
              container.settings.haloBackdropAdaptive,
              let screen = NotchGeometry.selectScreen(target: container.settings.displayTarget),
              let frame = panelWindow?.frame else { return }
        container.haloSampler.refresh(overlayRect: frame, on: screen)
    }

    // MARK: - Actions

    @objc private func togglePanel() {
        container.engine.toggleExpanded()
    }

    @objc private func restoreDismissed() {
        container.engine.restoreDismissed()
    }

    @objc private func runDemoGlow() {
        container.triggerDemoGlowSequence()
    }

    @objc func openSettings() {
        if settingsWindow == nil {
            let view = SettingsWindowView(container: container, settings: container.settings, l10n: container.l10n)
            let hosting = NSHostingController(rootView: view)
            let win = NSWindow(contentViewController: hosting)
            win.title = container.l10n.tr("settings.title")
            win.styleMask = [.titled, .closable, .miniaturizable]
            win.isReleasedWhenClosed = false
            win.center()
            settingsWindow = win
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
