import AppKit
import SwiftUI
import ItsytvCore

struct TVPlaybackShortcuts: View {
    static let sideButtonCenterInset: CGFloat = 32
    private static let buttonWidth: CGFloat = 44

    let playback: TVPlaybackControls
    let showsButtons: Bool

    var body: some View {
        HStack(spacing: 0) {
            if showsButtons {
                shortcut("Rewind 10 seconds", symbol: "gobackward.10") {
                    playback.jump(.backward)
                }
                .disabled(!playback.canJump(.backward))

                Spacer(minLength: 0)

                shortcut("Forward 10 seconds", symbol: "goforward.10") {
                    playback.jump(.forward)
                }
                .disabled(!playback.canJump(.forward))
            }
        }
        .padding(.horizontal, Self.sideButtonCenterInset - Self.buttonWidth / 2)
        .frame(maxWidth: .infinity)
        // Keep the pad and the controls below it stationary when the icons are hidden.
        .frame(height: 44, alignment: .top)
    }

    private func shortcut(
        _ title: LocalizedStringResource,
        symbol: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .frame(width: Self.buttonWidth, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(title)
        .help(title)
    }
}

struct TVNowPlaying: View {
    let playback: TVPlaybackControls

    var body: some View {
        if let item = playback.currentItem, let title = item.title {
            TVNowPlayingCard(playback: playback, item: item, title: title)
                .id(TVPlaybackItemKey(item))
        }
    }
}

private struct TVNowPlayingCard: View {
    let playback: TVPlaybackControls
    let item: NowPlayingState
    let title: String

    @State private var showsDetails = false

    private var subtitles: [String] {
        [item.artist, item.album]
            .compactMap { $0 }
            .reduce(into: [String]()) { labels, label in
                if !label.isEmpty, label != title, !labels.contains(label) {
                    labels.append(label)
                }
            }
    }

    var body: some View {
        let artwork = item.artworkData.flatMap { NSImage(data: $0) }
        let canExpand = artwork != nil || subtitles.count > 1

        VStack(alignment: .leading, spacing: 9) {
            Divider()

            if canExpand {
                Button {
                    showsDetails.toggle()
                } label: {
                    header(artwork: artwork, expandable: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint(showsDetails ? "Hide media details" : "Show media details")
            } else {
                header(artwork: artwork, expandable: false)
            }

            if showsDetails, let artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 132)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
            }

            if let duration = playback.timelineDuration(for: item) {
                TVPlaybackProgress(playback: playback, item: item, duration: duration)
            }
        }
        .onChange(of: canExpand) { _, available in
            if !available { showsDetails = false }
        }
    }

    private func header(artwork: NSImage?, expandable: Bool) -> some View {
        HStack(spacing: 10) {
            if !showsDetails || artwork == nil {
                thumbnail(artwork)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.isPlaying ? "Now Playing" : "Playback")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(title)
                    .fontWeight(.medium)
                    .lineLimit(showsDetails ? nil : 2)

                ForEach(showsDetails ? subtitles : Array(subtitles.prefix(1)), id: \.self) { label in
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(showsDetails ? nil : 1)
                }
            }

            Spacer(minLength: 0)
            if expandable {
                Image(systemName: showsDetails ? "chevron.up" : "chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }

    private func thumbnail(_ artwork: NSImage?) -> some View {
        Group {
            if let artwork {
                Image(nsImage: artwork).resizable().scaledToFill()
            } else {
                Image(systemName: "play.rectangle")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 48, height: 36)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }
}

private struct TVPlaybackProgress: View {
    let playback: TVPlaybackControls
    let item: NowPlayingState
    let duration: TimeInterval

    @GestureState private var draftPosition: TimeInterval?
    @FocusState private var seekTrackFocused: Bool
    @State private var pendingSeek: PendingSeek?

    private struct PendingSeek: Identifiable {
        let id = UUID()
        let position: TimeInterval
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: item.isPlaying ? 0.25 : 1)) { tick in
            let position = bounded(
                draftPosition ?? pendingSeek?.position ?? playback.position(for: item, at: tick.date) ?? 0
            )

            VStack(spacing: 2) {
                if playback.canSeek(in: item) {
                    seekTrack(at: position)
                } else {
                    ProgressView(value: position, total: duration)
                        .accessibilityLabel("Playback progress")
                }

                HStack {
                    Text(timeLabel(position))
                        .accessibilityLabel(Text("Elapsed time: \(timeLabel(position))"))
                    Spacer()
                    Text("−\(timeLabel(duration - position))")
                        .accessibilityLabel(Text("Remaining time: \(timeLabel(duration - position))"))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
        .onChange(of: item.timestamp) { _, _ in
            if let pendingSeek, let position = playback.position(for: item, at: .now),
               abs(position - pendingSeek.position) <= 2 {
                self.pendingSeek = nil
            }
        }
        .onChange(of: playback.canSeek(in: item)) { _, canSeek in
            if !canSeek { pendingSeek = nil }
        }
        .task(id: pendingSeek?.id) {
            guard let id = pendingSeek?.id else { return }
            do {
                try await Task.sleep(for: .seconds(2))
            } catch {
                return
            }
            if pendingSeek?.id == id { pendingSeek = nil }
        }
    }

    private func seekTrack(at position: TimeInterval) -> some View {
        GeometryReader { geometry in
            track(position: position, width: geometry.size.width)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($draftPosition) { value, draft, _ in
                            draft = seekPosition(at: value.location.x, width: geometry.size.width)
                        }
                        .onEnded { value in
                            commitSeek(to: seekPosition(at: value.location.x, width: geometry.size.width))
                            seekTrackFocused = false
                        }
                )
        }
        .frame(height: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue(Text(timeLabel(position)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: commitSeek(to: position + 10)
            case .decrement: commitSeek(to: position - 10)
            @unknown default: break
            }
        }
        .focusable()
        .focused($seekTrackFocused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) {
            commitSeek(to: position - 10)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            commitSeek(to: position + 10)
            return .handled
        }
    }

    private func track(position: TimeInterval, width: CGFloat) -> some View {
        let thumbDiameter: CGFloat = 10
        let availableWidth = max(width - thumbDiameter, 0)
        let offset = availableWidth * CGFloat(position / duration)

        return ZStack(alignment: .leading) {
            Capsule()
                .fill(.quaternary)
                .frame(height: 4)
            Capsule()
                .fill(Color.accentColor)
                .frame(width: offset + thumbDiameter / 2, height: 4)
            Circle()
                .fill(Color.primary)
                .frame(width: thumbDiameter, height: thumbDiameter)
                .scaleEffect(seekTrackFocused ? 1.35 : 1)
                .offset(x: offset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func seekPosition(at x: CGFloat, width: CGFloat) -> TimeInterval {
        bounded(Double((x - 5) / max(width - 10, 1)) * duration)
    }

    private func bounded(_ position: TimeInterval) -> TimeInterval {
        min(max(position, 0), duration)
    }

    private func commitSeek(to target: TimeInterval) {
        guard playback.canSeek(in: item), target.isFinite else { return }
        let position = bounded(target)
        pendingSeek = PendingSeek(position: position)
        playback.seek(to: position, in: item)
    }

    private func timeLabel(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.down)).formatted(
            .time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond)
        )
    }
}

#if DEBUG
struct TVPlaybackDiagnostics: View {
    let playback: TVPlaybackControls

    private var player: MRPManager { playback.player }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            VStack(alignment: .leading, spacing: 4) {
                Divider()
                Text("Playback Diagnostics")
                    .fontWeight(.semibold)

                if let item = player.nowPlaying {
                    LabeledContent("Duration", value: seconds(item.duration))
                    LabeledContent("Reported position", value: seconds(item.elapsedTime))
                    LabeledContent("Estimated position", value: seconds(playback.position(for: item, at: .now)))
                    LabeledContent("Playback rate", value: item.playbackRate.formatted())
                    LabeledContent("Artwork") {
                        Text(item.artworkData?.isEmpty == false ? "Received" : "Unavailable")
                    }
                    LabeledContent("Seek command", value: seekStatus)
                }

                Text(sliderStatus)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if player.isConnected {
                    Button("Refresh Playback State") { player.refreshNowPlaying() }
                }
            }
            .font(.caption)
            .textSelection(.enabled)
        }
    }

    private var seekStatus: String {
        if player.supportedCommands.contains(.seekToPlaybackPosition) { return String(localized: "Reported") }
        return player.supportedCommands.isEmpty
            ? String(localized: "No commands reported")
            : String(localized: "Not reported")
    }

    private var sliderStatus: String {
        guard player.isConnected else { return String(localized: "The playback connection is unavailable.") }
        guard let item = player.nowPlaying else { return String(localized: "No playback item reported.") }
        guard let title = item.title, !title.isEmpty else { return String(localized: "No playback title reported.") }
        guard let duration = item.duration, duration.isFinite, duration > 0 else {
            return String(localized: "The player hasn’t reported a finite duration.")
        }
        guard let elapsed = item.elapsedTime, elapsed.isFinite, elapsed >= 0 else {
            return String(localized: "The player hasn’t reported a playback position.")
        }
        guard playback.currentItem != nil else { return String(localized: "The player reports playback at the end.") }
        return playback.canSeek(in: item)
            ? String(localized: "Scrubbing is available.")
            : String(localized: "Timing is available. The player hasn’t advertised seeking.")
    }

    private func seconds(_ value: TimeInterval?) -> String {
        guard let value, value.isFinite else { return String(localized: "Unavailable") }
        return String(localized: "\(value.formatted(.number.precision(.fractionLength(1)))) s")
    }
}
#endif
