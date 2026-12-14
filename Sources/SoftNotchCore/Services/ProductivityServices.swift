import AppKit
import EventKit
import Foundation
import Combine

// MARK: - Downloads Monitor

@MainActor
public final class FolderDownloadsMonitor: DownloadsMonitoring {
    public private(set) var activeCount = 0
    public private(set) var progress = 0.0
    public private(set) var latestFileName = ""
    public var onChange: ((Int, Double, String) -> Void)?

    private var timer: Timer?
    private let downloadsURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
    private let partialExtensions = Set(["download", "crdownload", "part", "opdownload"])

    public init() {}

    public func start() {
        guard timer == nil else { return }
        scan()
        let t = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.scan() }
        }
        t.tolerance = 0.3
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func scan() {
        guard let dir = downloadsURL else { return }
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let active = urls.filter { partialExtensions.contains($0.pathExtension.lowercased()) }
        let newCount = active.count
        let newName = active.first?.deletingPathExtension().lastPathComponent ?? ""
        let approxProgress = newCount > 0 ? 0.55 : 0.0

        if newCount != activeCount || newName != latestFileName {
            activeCount = newCount
            latestFileName = newName
            progress = approxProgress
            onChange?(activeCount, progress, latestFileName)
        }
    }
}

// MARK: - Calendar Service (EventKit)

@MainActor
public final class CalendarService: CalendarProviding, ObservableObject {
    @Published public private(set) var nextEventTitle: String?
    @Published public private(set) var nextEventStartDate: Date?
    @Published public private(set) var hasAccess = false

    private let store = EKEventStore()

    public init() {
        hasAccess = EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    public func requestAccess() {
        store.requestFullAccessToEvents { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.hasAccess = granted
                if granted { self?.refresh() }
            }
        }
    }

    public func refresh() {
        hasAccess = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        guard hasAccess else { return }
        let now = Date()
        let end = Calendar.current.date(byAdding: .hour, value: 24, to: now) ?? now.addingTimeInterval(86400)
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
        let events = store.events(matching: predicate)
            .filter { !$0.isAllDay && $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
        nextEventTitle = events.first?.title
        nextEventStartDate = events.first?.startDate
    }
}

// MARK: - RAM-Only Clipboard History

public enum ClipboardItemKind: Sendable {
    case text
    case image
    case files
}

public struct ClipboardEntry: Identifiable, Sendable {
    public let id = UUID()
    public let kind: ClipboardItemKind
    public let text: String?
    public let image: NSImage?
    public let urls: [URL]

    public var preview: String {
        switch kind {
        case .text:
            let cleaned = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return String(cleaned.prefix(80)).replacingOccurrences(of: "\n", with: " ")
        case .image:
            let w = Int(image?.size.width ?? 0)
            let h = Int(image?.size.height ?? 0)
            return "Image \(w)×\(h)"
        case .files:
            return urls.map(\.lastPathComponent).joined(separator: ", ")
        }
    }
}

@MainActor
public final class ClipboardStore: ObservableObject {
    @Published public private(set) var items: [ClipboardEntry] = []
    private var timer: Timer?
    private var lastChangeCount = -1
    private let maxItems = 30
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func start() {
        guard timer == nil else { return }
        lastChangeCount = NSPasteboard.general.changeCount
        let t = Timer(timeInterval: 0.7, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
        t.tolerance = 0.25
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    public func clear() {
        items.removeAll()
    }

    public func restore(_ entry: ClipboardEntry) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch entry.kind {
        case .text: pb.setString(entry.text ?? "", forType: .string)
        case .image: if let img = entry.image { pb.writeObjects([img]) }
        case .files: pb.writeObjects(entry.urls as [NSURL])
        }
        lastChangeCount = pb.changeCount
    }

    private func poll() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        let entry: ClipboardEntry?
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            entry = ClipboardEntry(kind: .files, text: nil, image: nil, urls: urls)
        } else if let imgs = pb.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage], let first = imgs.first {
            entry = ClipboardEntry(kind: .image, text: nil, image: first, urls: [])
        } else if let text = pb.string(forType: .string), !text.isEmpty {
            entry = ClipboardEntry(kind: .text, text: text, image: nil, urls: [])
        } else {
            entry = nil
        }

        guard let entry else { return }
        if items.first?.preview == entry.preview { return }
        items.insert(entry, at: 0)
        if items.count > maxItems {
            items.removeLast(items.count - maxItems)
        }
    }
}

// MARK: - File Tray & AirDrop

@MainActor
public final class FileTrayStore: ObservableObject {
    @Published public private(set) var urls: [URL] = []
    private let defaults: UserDefaults
    private let key = "SoftNotch.fileTray"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let paths = defaults.stringArray(forKey: key) ?? []
        self.urls = paths.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    public func add(urls newURLs: [URL]) {
        for url in newURLs where !urls.contains(url) {
            urls.insert(url, at: 0)
        }
        if urls.count > 20 { urls = Array(urls.prefix(20)) }
        persist()
    }

    public func remove(_ url: URL) {
        urls.removeAll { $0 == url }
        persist()
    }

    public func clear() {
        urls.removeAll()
        persist()
    }

    public func sendViaAirDrop(_ items: [URL]? = nil) {
        let targets = items ?? urls
        guard !targets.isEmpty else { return }
        if let service = NSSharingService(named: .sendViaAirDrop) {
            service.perform(withItems: targets)
        }
    }

    private func persist() {
        defaults.set(urls.map(\.path), forKey: key)
    }
}

// MARK: - Quick Notes

@MainActor
public final class QuickNotesStore: ObservableObject {
    @Published public var text: String {
        didSet { defaults.set(text, forKey: key) }
    }
    private let defaults: UserDefaults
    private let key = "SoftNotch.quickNotes"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.text = defaults.string(forKey: key) ?? ""
    }
}

// MARK: - Timer

@MainActor
public final class NotchTimerController: ObservableObject {
    @Published public private(set) var isActive = false
    @Published public private(set) var isRunning = false
    @Published public private(set) var remainingSeconds: TimeInterval = 0
    @Published public private(set) var totalSeconds: TimeInterval = 0
    @Published public var label: String = "Timer"

    public var onStateChange: ((Bool, TimeInterval, TimeInterval, String, Bool) -> Void)?
    private var timer: Timer?

    public init() {}

    public func start(minutes: Double, label: String = "Timer") {
        let total = max(5, minutes * 60)
        self.label = label
        self.totalSeconds = total
        self.remainingSeconds = total
        self.isActive = true
        self.isRunning = true
        armTimer()
        emit()
    }

    public func togglePause() {
        guard isActive else { return }
        isRunning.toggle()
        if isRunning { armTimer() } else { timer?.invalidate(); timer = nil }
        emit()
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        isActive = false
        isRunning = false
        remainingSeconds = 0
        emit()
    }

    private func armTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        guard isRunning else { return }
        if remainingSeconds > 1 {
            remainingSeconds -= 1
            emit()
        } else {
            remainingSeconds = 0
            isRunning = false
            timer?.invalidate()
            timer = nil
            NSSound.beep()
            stop()
        }
    }

    private func emit() {
        onStateChange?(isActive, remainingSeconds, totalSeconds, label, isRunning)
    }
}
