import SwiftUI
import SoftNotchCore

struct MediaExpandedView: View {
    @ObservedObject var container: AppContainer
    @ObservedObject var l10n: L10n
    let mediaState: NowPlayingState?

    @State private var showLyrics = false
    @State private var lyrics: [LyricLine] = []
    @State private var isLoadingLyrics = false
    @State private var lastTrackKey = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let media = mediaState, !media.title.isEmpty {
                HStack(spacing: 12) {
                    if let art = media.artwork {
                        Image(nsImage: art)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.1))
                            .frame(width: 56, height: 56)
                            .overlay(
                                Image(systemName: "music.note")
                                    .font(.system(size: 22))
                                    .foregroundStyle(.white.opacity(0.7))
                            )
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(media.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if !media.artist.isEmpty {
                            Text(media.artist)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.65))
                                .lineLimit(1)
                        }
                        if media.duration > 1 {
                            GeometryReader { geo in
                                let fraction = min(1.0, max(0.0, media.elapsed / media.duration))
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.white.opacity(0.16))
                                    Capsule()
                                        .fill(accentColor(for: media))
                                        .frame(width: geo.size.width * fraction)
                                }
                            }
                            .frame(height: 4)
                            .padding(.top, 5)
                        }
                    }

                    Spacer()

                    AudioVisualizerView(isPlaying: media.isPlaying, barColor: accentColor(for: media))
                }

                HStack(spacing: 16) {
                    Text(formatTime(media.elapsed))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))

                    Spacer()

                    Button { container.mediaStream.previousTrack() } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 14))
                    }
                    .buttonStyle(.plain)

                    Button { container.mediaStream.togglePlayPause() } label: {
                        Image(systemName: media.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 26))
                    }
                    .buttonStyle(.plain)

                    Button { container.mediaStream.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if container.settings.lyricsEnabled {
                        Button {
                            showLyrics.toggle()
                            if showLyrics { loadLyricsIfNeeded(for: media) }
                        } label: {
                            Image(systemName: "quote.bubble")
                                .font(.system(size: 13))
                                .foregroundStyle(showLyrics ? accentColor(for: media) : .white.opacity(0.65))
                        }
                        .buttonStyle(.plain)
                        .help(l10n.tr("media.lyrics"))
                    }

                    Text(formatTime(media.duration))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .foregroundStyle(.white)

                if showLyrics && container.settings.lyricsEnabled {
                    Divider().overlay(Color.white.opacity(0.12))
                    if isLoadingLyrics {
                        Text(l10n.tr("media.lyricsLoading"))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.6))
                    } else if lyrics.isEmpty {
                        Text(l10n.tr("media.lyricsUnavailable"))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.5))
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(lyrics) { line in
                                    Text(line.text)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 84)
                    }
                }
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "music.quarternote.3")
                        .font(.system(size: 24))
                        .foregroundStyle(.white.opacity(0.45))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.tr("media.nothingPlaying"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Text(l10n.tr("media.openPlayer"))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
            }
        }
        .onChange(of: mediaState?.title) { _, _ in
            if showLyrics, let media = mediaState {
                loadLyricsIfNeeded(for: media)
            }
        }
    }

    private func accentColor(for media: NowPlayingState) -> Color {
        media.accentColor.map { Color(nsColor: $0) } ?? container.settings.theme.accentColor
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let s = Int(seconds)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func loadLyricsIfNeeded(for media: NowPlayingState) {
        let key = "\(media.title)|\(media.artist)"
        guard key != lastTrackKey else { return }
        lastTrackKey = key
        isLoadingLyrics = true
        let provider = container.lyricsProvider
        Task {
            let fetched = await provider.fetchLyrics(title: media.title, artist: media.artist, duration: media.duration)
            await MainActor.run {
                self.lyrics = fetched
                self.isLoadingLyrics = false
            }
        }
    }
}
