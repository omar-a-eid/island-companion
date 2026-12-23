import SwiftUI

struct NowPlayingView: View {
    let store: PlayerStore
    let volume: VolumeStore
    let browser: MusicBrowser
    let isBrowsing: Bool
    let browse: (Bool) -> Void
    let openSettings: () -> Void

    var body: some View {
        if isBrowsing, browser.isOn { MusicBrowserView(browser: browser) { browse(false) } } else { player }
    }

    private func findSong() {
        guard browser.isOn else { return openSettings() }
        browser.follow(store.current)
        browse(true)
    }

    private var player: some View {
        Group {
            if let playing = store.current {
                GeometryReader { proxy in
                    HStack(spacing: 22) {
                        Artwork(store: store, side: min(proxy.size.height, 190))
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .top) {
                                Text(playing.title).font(.system(size: 20, weight: .semibold)).lineLimit(2)
                                Spacer(minLength: 6)
                                IconButton(title: "Find a song", symbol: "magnifyingglass", isProminent: true, action: findSong)
                            }
                            if let artist = playing.artist {
                                Text(artist).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.secondaryText).lineLimit(1)
                            }
                            Spacer(minLength: 6)
                            PlaybackProgress(store: store, playing: playing)
                            // Transport controls keep their direction in right-to-left layouts.
                            HStack(spacing: 14) {
                                PlayerControls(store: store)
                                Spacer(minLength: 0)
                                VolumeSlider(store: volume).frame(maxWidth: 150)
                            }
                            .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            } else {
                VStack(spacing: 8) {
                    Text("Nothing is playing").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.secondaryText)
                    Button("Find a song", action: findSong).buttonStyle(.action())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear(perform: volume.start)
    }
}

struct Cover: View {
    let store: PlayerStore
    let side: CGFloat
    @Environment(\.accent) private var accent

    var body: some View {
        ZStack {
            if let image = store.artwork {
                Image(nsImage: image).resizable().scaledToFill().transition(.opacity)
            } else {
                Rectangle().fill(accent.gradient.opacity(0.35))
                    .overlay { Image(systemName: "music.note").font(.system(size: side * 0.42, weight: .medium)).foregroundStyle(accent) }
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: min(max(side * 0.12, 5.5), 16), style: .continuous))
        .animation(.easeOut(duration: 0.25), value: store.artwork)
    }
}

struct Artwork: View {
    let store: PlayerStore
    let side: CGFloat

    var body: some View {
        Button(action: store.openPlayer) { Cover(store: store, side: side) }
        .buttonStyle(PressableStyle())
        .help("Open the player")
        .accessibilityLabel("Open the player")
    }
}

private struct PlayerControls: View {
    let store: PlayerStore
    private static let skip = 10.0

    var body: some View {
        let isPlaying = store.current?.isPlaying == true
        HStack(spacing: 8) {
            if canSeek { button("Back 10 seconds", "gobackward.10", 30) { store.skip(by: -Self.skip) } }
            button("Previous track", "backward.fill", 34) { store.send(.previous) }
            button("Play or pause", isPlaying ? "pause.fill" : "play.fill", 44) { store.send(.togglePlay) }
            button("Next track", "forward.fill", 34) { store.send(.next) }
            if canSeek { button("Forward 10 seconds", "goforward.10", 30) { store.skip(by: Self.skip) } }
        }
    }

    private var canSeek: Bool { (store.current?.duration ?? 0) > 0 && store.current?.elapsed != nil }

    private func button(_ title: LocalizedStringKey, _ symbol: String, _ side: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: side * 0.42, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: side, height: side)
                .glassButton()
        }
        .buttonStyle(PressableStyle(pressedScale: 0.88))
        .help(title)
        .accessibilityLabel(title)
    }
}

private struct PlaybackProgress: View {
    let store: PlayerStore
    let playing: NowPlaying
    @State private var dragged: Double?

    var body: some View {
        if let duration = playing.duration, duration > 0 {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                let position = dragged ?? playing.position(at: timeline.date) ?? 0
                VStack(spacing: 1) {
                    LineSlider(fraction: position / duration) { dragged = $0 * duration } end: {
                        if let dragged { store.seek(to: dragged) }
                        dragged = nil
                    }
                    HStack {
                        Text(verbatim: Self.clock(position))
                        Spacer()
                        Text(verbatim: Self.clock(duration))
                    }
                    .font(.system(size: 10, weight: .medium, design: .rounded)).monospacedDigit().foregroundStyle(Theme.secondaryText)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityRepresentation {
                Slider(value: Binding { playing.position(at: .now) ?? 0 } set: { store.seek(to: $0) }, in: 0...duration) { Text("Position") }
            }
        }
    }

    private static func clock(_ seconds: Double) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}

private struct VolumeSlider: View {
    let store: VolumeStore

    var body: some View {
        if let level = store.level {
            HStack(spacing: 7) {
                Image(systemName: level == 0 ? "speaker.slash.fill" : "speaker.wave.3.fill", variableValue: level)
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
                    .frame(width: 18)
                LineSlider(fraction: level, change: store.set)
            }
            .accessibilityRepresentation {
                Slider(value: Binding { store.level ?? 0 } set: { store.set($0) }) { Text("Volume") }
            }
        }
    }
}
