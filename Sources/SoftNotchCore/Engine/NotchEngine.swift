import Foundation
import SwiftUI
import Combine

@MainActor
public final class NotchEngine: ObservableObject {
    @Published public private(set) var presentationState: NotchPresentationState = .compact
    @Published public private(set) var activeLiveActivity: LiveActivityItem?
    @Published public private(set) var activeTemporaryAlert: TemporaryAlertItem?
    @Published public private(set) var activeSystemAlert: NotchAlertKind = .off
    @Published public private(set) var isHiddenByUser: Bool = false
    @Published public private(set) var selectedDeckTab: ExpandedDeckTab = .media
    @Published public private(set) var geometry: NotchGeometry

    private var liveActivityStack: [LiveActivityItem] = []
    private var dismissedActivityIDs: [String] = []
    private var temporaryQueue: [TemporaryAlertItem] = []
    private var preferredLiveActivityID: String?

    private var temporaryDismissTask: Task<Void, Never>?
    private var queueDrainTask: Task<Void, Never>?

    private let queuePacingDelay: TimeInterval
    private let animationsProvider: () -> NotchAnimations

    public init(
        initialGeometry: NotchGeometry = NotchGeometry.compute(
            input: ScreenMetricsInput(
                frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 944),
                safeAreaTopInset: 38,
                auxiliaryTopLeftMaxX: 660,
                auxiliaryTopRightMinX: 852
            ),
            surfaceMode: .automatic
        ),
        queuePacingDelay: TimeInterval = 0.08,
        animations: @escaping () -> NotchAnimations = { .fluid }
    ) {
        self.geometry = initialGeometry
        self.queuePacingDelay = max(0, queuePacingDelay)
        self.animationsProvider = animations
    }

    deinit {
        temporaryDismissTask?.cancel()
        queueDrainTask?.cancel()
    }

    public var animations: NotchAnimations { animationsProvider() }

    public var allLiveActivities: [LiveActivityItem] { liveActivityStack }

    public var canRestoreDismissed: Bool {
        isHiddenByUser || !dismissedActivityIDs.isEmpty
    }

    public func updateGeometry(_ newGeometry: NotchGeometry) {
        guard geometry != newGeometry else { return }
        geometry = newGeometry
    }

    public func selectDeckTab(_ tab: ExpandedDeckTab) {
        selectedDeckTab = tab
    }

    public func setSystemAlert(_ alert: NotchAlertKind) {
        guard activeSystemAlert != alert else { return }
        activeSystemAlert = alert
    }

    // MARK: - Live Activities

    public func upsertLiveActivity(_ item: LiveActivityItem) {
        dismissedActivityIDs.removeAll { $0 == item.id }

        if let idx = liveActivityStack.firstIndex(where: { $0.id == item.id }) {
            liveActivityStack[idx] = item
        } else {
            liveActivityStack.append(item)
        }
        sortLiveActivities()
        refreshActiveLiveActivity()

        if !isHiddenByUser, presentationState == .hidden {
            presentationState = .compact
        }
    }

    public func removeLiveActivity(id: String) {
        if preferredLiveActivityID == id {
            preferredLiveActivityID = nil
        }
        liveActivityStack.removeAll { $0.id == id }
        dismissedActivityIDs.removeAll { $0 == id }
        refreshActiveLiveActivity()
    }

    public func setPreferredLiveActivity(id: String?) {
        preferredLiveActivityID = id
        refreshActiveLiveActivity()
    }

    public func cycleLiveActivity() {
        let visible = visibleLiveActivities()
        guard visible.count > 1 else { return }
        if let currentID = activeLiveActivity?.id,
           let idx = visible.firstIndex(where: { $0.id == currentID }) {
            let next = visible[(idx + 1) % visible.count]
            setPreferredLiveActivity(id: next.id)
        } else {
            setPreferredLiveActivity(id: visible.first?.id)
        }
    }

    private func sortLiveActivities() {
        liveActivityStack.sort { lhs, rhs in
            if lhs.priority != rhs.priority {
                return lhs.priority > rhs.priority
            }
            return lhs.id < rhs.id
        }
    }

    private func visibleLiveActivities() -> [LiveActivityItem] {
        liveActivityStack.filter { !dismissedActivityIDs.contains($0.id) }
    }

    private func refreshActiveLiveActivity() {
        let visible = visibleLiveActivities()
        if let preferredID = preferredLiveActivityID,
           let match = visible.first(where: { $0.id == preferredID }) {
            activeLiveActivity = match
        } else {
            activeLiveActivity = visible.first
        }
    }

    // MARK: - Temporary Alerts Queue

    public func showTemporaryAlert(_ alert: TemporaryAlertItem) {
        // Coalesce updates to the currently visible temporary alert (e.g. rapid volume/brightness steps)
        if activeTemporaryAlert?.id == alert.id {
            activeTemporaryAlert = alert
            if presentationState != .expanded {
                presentationState = .temporaryAlert
            }
            armTemporaryTimer(duration: alert.duration)
            temporaryQueue.removeAll { $0.id == alert.id }
            return
        }

        // Replace existing queued item with same id
        if let queuedIndex = temporaryQueue.firstIndex(where: { $0.id == alert.id }) {
            temporaryQueue[queuedIndex] = alert
            return
        }

        // If nothing is currently shown or the incoming alert preempts (e.g. hardware volume/brightness), display immediately
        if alert.preemptsCurrent || (activeTemporaryAlert == nil && queueDrainTask == nil) {
            queueDrainTask?.cancel()
            queueDrainTask = nil
            presentTemporaryAlert(alert)
        } else {
            temporaryQueue.append(alert)
        }
    }

    public func dismissTemporaryAlert() {
        temporaryDismissTask?.cancel()
        temporaryDismissTask = nil
        activeTemporaryAlert = nil
        reconcilePresentationAfterTemporary()
        drainNextTemporaryIfNeeded()
    }

    private func presentTemporaryAlert(_ alert: TemporaryAlertItem) {
        activeTemporaryAlert = alert
        if presentationState != .expanded {
            presentationState = .temporaryAlert
        }
        armTemporaryTimer(duration: alert.duration)
    }

    private func armTemporaryTimer(duration: TimeInterval) {
        temporaryDismissTask?.cancel()
        let safeDuration = max(0.2, duration)
        temporaryDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(safeDuration * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.activeTemporaryAlert = nil
            self.reconcilePresentationAfterTemporary()
            self.drainNextTemporaryIfNeeded()
        }
    }

    private func drainNextTemporaryIfNeeded() {
        guard activeTemporaryAlert == nil, !temporaryQueue.isEmpty else { return }
        let next = temporaryQueue.removeFirst()
        queueDrainTask?.cancel()
        if queuePacingDelay <= 0.001 {
            presentTemporaryAlert(next)
            return
        }
        queueDrainTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((self?.queuePacingDelay ?? 0.08) * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.queueDrainTask = nil
            self.presentTemporaryAlert(next)
        }
    }

    private func reconcilePresentationAfterTemporary() {
        if presentationState == .expanded { return }
        presentationState = isHiddenByUser ? .hidden : .compact
    }

    // MARK: - Expand / Collapse / Dismiss / Restore

    public func expand(tab: ExpandedDeckTab? = nil) {
        if let tab { selectedDeckTab = tab }
        isHiddenByUser = false
        withAnimation(animations.expand) {
            presentationState = .expanded
        }
    }

    public func collapse() {
        guard presentationState == .expanded else { return }
        withAnimation(animations.collapse) {
            presentationState = activeTemporaryAlert != nil ? .temporaryAlert : (isHiddenByUser ? .hidden : .compact)
        }
    }

    public func toggleExpanded() {
        if presentationState == .expanded {
            collapse()
        } else {
            expand()
        }
    }

    /// Swipe-to-dismiss interaction: collapses expanded view or hides active Live Activity / capsule.
    public func handleSwipeDismiss() {
        if presentationState == .expanded {
            collapse()
            return
        }
        if activeTemporaryAlert != nil {
            dismissTemporaryAlert()
            return
        }
        if let active = activeLiveActivity {
            dismissedActivityIDs.append(active.id)
            refreshActiveLiveActivity()
        } else {
            isHiddenByUser = true
            withAnimation(animations.collapse) {
                presentationState = .hidden
            }
        }
    }

    public func restoreDismissed() {
        isHiddenByUser = false
        if !dismissedActivityIDs.isEmpty {
            dismissedActivityIDs.removeLast()
            refreshActiveLiveActivity()
        }
        withAnimation(animations.expand) {
            presentationState = .compact
        }
    }
}
