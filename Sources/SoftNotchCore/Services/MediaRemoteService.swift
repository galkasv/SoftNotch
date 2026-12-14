import AppKit
import Foundation
import ImageIO

@MainActor
public final class MediaRemoteService: MediaStreaming {
    public private(set) var current: NowPlayingState?
    public var onUpdate: ((NowPlayingState?) -> Void)?

    private var streamProcess: Process?
    private var lifelinePipe: Pipe?
    private var buffer = Data()
    private var state: [String: Any] = [:]
    private var failures = 0
    private var startedAt = Date()
    private var stamp = Date()
    private var cachedArtwork: NSImage?
    private var cachedAccent: NSColor?

    private typealias SendCommandFn = @convention(c) (UInt32, UnsafeRawPointer?) -> Bool
    private var sendCommandFn: SendCommandFn?

    public init() {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        if let handle = dlopen(path, RTLD_NOW),
           let sym = dlsym(handle, "MRMediaRemoteSendCommand") {
            sendCommandFn = unsafeBitCast(sym, to: SendCommandFn.self)
        }
    }

    public func start() {
        guard streamProcess == nil, failures < 3 else { return }
        guard let resources = Bundle.main.resourceURL?.appendingPathComponent("mediaremote") else { return }
        let script = resources.appendingPathComponent("mediaremote-adapter.pl").path
        let framework = resources.appendingPathComponent("MediaRemoteAdapter.framework").path
        guard FileManager.default.fileExists(atPath: script) else { return }

        let proc = Process()
        let out = Pipe()
        let life = Pipe()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = [
            "-c",
            "exec 3<&0; /usr/bin/perl \"$@\" </dev/null & p=$!; (read _ <&3; kill $p 2>/dev/null) & trap 'kill $p 2>/dev/null; exit 0' TERM; wait $p",
            "softnotch-media",
            script,
            framework,
            "stream",
            "--micros",
            "--debounce=100"
        ]
        proc.standardInput = life
        proc.standardOutput = out
        proc.standardError = FileHandle.nullDevice

        out.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            DispatchQueue.main.async {
                self?.ingest(data)
            }
        }

        proc.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.streamProcess = nil
                self.lifelinePipe = nil
                if Date().timeIntervalSince(self.startedAt) < 5 {
                    self.failures += 1
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    self.start()
                }
            }
        }

        do {
            try proc.run()
            streamProcess = proc
            lifelinePipe = life
            startedAt = Date()
        } catch {
            failures += 1
        }
    }

    public func stop() {
        streamProcess?.terminationHandler = nil
        lifelinePipe?.fileHandleForWriting.closeFile()
        lifelinePipe = nil
        streamProcess?.terminate()
        streamProcess = nil
    }

    public func togglePlayPause() {
        _ = sendCommandFn?(2, nil)
    }

    public func nextTrack() {
        _ = sendCommandFn?(4, nil)
    }

    public func previousTrack() {
        _ = sendCommandFn?(5, nil)
    }

    public func seek(to seconds: TimeInterval) {
        guard let resources = Bundle.main.resourceURL?.appendingPathComponent("mediaremote") else { return }
        let script = resources.appendingPathComponent("mediaremote-adapter.pl").path
        let framework = resources.appendingPathComponent("MediaRemoteAdapter.framework").path
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        proc.arguments = [script, framework, "seek", String(Int64(max(0, seconds) * 1_000_000))]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
    }

    private func ingest(_ data: Data) {
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 10) {
            let line = Data(buffer[..<newline])
            buffer.removeSubrange(...newline)
            guard let json = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  let payload = json["payload"] as? [String: Any] else { continue }

            if json["diff"] as? Bool == true {
                for (key, value) in payload {
                    if value is NSNull {
                        state.removeValue(forKey: key)
                    } else {
                        state[key] = value
                    }
                }
            } else {
                state = payload
            }

            if payload.keys.contains("artworkData") || (json["diff"] as? Bool != true) {
                cachedArtwork = Self.decodeArtwork(from: state["artworkData"] as? String)
                cachedAccent = cachedArtwork.flatMap { Self.dominantColor(from: $0) }
            }

            var decoded = Self.decodeState(state)
            decoded?.artwork = cachedArtwork
            decoded?.accentColor = cachedAccent
            current = decoded
            stamp = Date()
            onUpdate?(decoded)
        }
        if buffer.count > 8_000_000 {
            buffer.removeAll()
        }
    }

    public static func decodeState(_ state: [String: Any]) -> NowPlayingState? {
        guard let title = state["title"] as? String, !title.isEmpty else { return nil }
        let duration = (state["durationMicros"] as? Double ?? 0) / 1_000_000.0
        let elapsed = (state["elapsedTimeNowMicros"] as? Double ?? state["elapsedTimeMicros"] as? Double ?? 0) / 1_000_000.0
        return NowPlayingState(
            title: title,
            artist: state["artist"] as? String ?? "",
            duration: duration,
            elapsed: elapsed,
            isPlaying: state["playing"] as? Bool ?? false,
            sourceBundleID: state["parentApplicationBundleIdentifier"] as? String ?? state["bundleIdentifier"] as? String
        )
    }

    public static func decodeArtwork(from base64: String?) -> NSImage? {
        guard let base64, base64.utf8.count <= 8_000_000,
              let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceThumbnailMaxPixelSize: 128,
                  kCGImageSourceCreateThumbnailWithTransform: true
              ] as CFDictionary) else { return nil }
        return NSImage(cgImage: thumb, size: NSSize(width: 64, height: 64))
    }

    public static func dominantColor(from image: NSImage) -> NSColor? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let size = 8
        let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: info
        ), let ptr = ctx.data else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: size, height: size))
        let bytes = ptr.bindMemory(to: UInt8.self, capacity: size * size * 4)
        var rSum = 0.0, gSum = 0.0, bSum = 0.0, count = 0.0
        for i in 0..<(size * size) {
            let r = Double(bytes[i * 4]) / 255.0
            let g = Double(bytes[i * 4 + 1]) / 255.0
            let b = Double(bytes[i * 4 + 2]) / 255.0
            let maxC = max(r, g, b), minC = min(r, g, b)
            let sat = maxC > 0 ? (maxC - minC) / maxC : 0
            let weight = 0.3 + sat * 1.5
            rSum += r * weight
            gSum += g * weight
            bSum += b * weight
            count += weight
        }
        guard count > 0 else { return nil }
        return NSColor(srgbRed: rSum / count, green: gSum / count, blue: bSum / count, alpha: 1.0)
    }
}

// MARK: - Optional Lyrics Provider (LRCLIB)

public final class LRCLIBLyricsProvider: LyricsProviding, @unchecked Sendable {
    private let session: URLSession

    public init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        self.session = URLSession(configuration: config)
    }

    public func fetchLyrics(title: String, artist: String, duration: TimeInterval) async -> [LyricLine] {
        guard !title.isEmpty else { return [] }
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        var items = [URLQueryItem(name: "track_name", value: title)]
        if !artist.isEmpty { items.append(URLQueryItem(name: "artist_name", value: artist)) }
        if duration > 1 { items.append(URLQueryItem(name: "duration", value: "\(Int(duration.rounded()))")) }
        components.queryItems = items
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url)
        request.setValue("SoftNotch/1.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
            if let synced = json["syncedLyrics"] as? String, !synced.isEmpty {
                return Self.parseLRC(synced)
            }
            if let plain = json["plainLyrics"] as? String, !plain.isEmpty {
                return plain.split(separator: "\n").map { LyricLine(time: nil, text: String($0)) }
            }
            return []
        } catch {
            return []
        }
    }

    public static func parseLRC(_ lrc: String) -> [LyricLine] {
        let regex = try? NSRegularExpression(pattern: #"^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$"#)
        var lines: [LyricLine] = []
        for raw in lrc.components(separatedBy: .newlines) {
            let ns = raw as NSString
            if let match = regex?.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)),
               match.numberOfRanges >= 4 {
                let mins = Double(ns.substring(with: match.range(at: 1))) ?? 0
                let secs = Double(ns.substring(with: match.range(at: 2))) ?? 0
                let text = ns.substring(with: match.range(at: 3)).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty {
                    lines.append(LyricLine(time: mins * 60.0 + secs, text: text))
                }
            }
        }
        return lines
    }
}
