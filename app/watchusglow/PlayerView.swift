import SwiftUI
import AVKit
import AetherEngine

struct PlayerView: View {
    let engine: AetherEngine
    let url: URL
    /// Called after Menu stops playback.
    let onClose: (() -> Void)?

    @State private var format: VideoFormat = .sdr
    @State private var sourceFormat: VideoFormat = .sdr
    @State private var awaitingDisplay = false
    @State private var firstFrame = false
    @State private var errorKind: String?
    @State private var state: PlaybackState = .idle
    /// Where the running seek goes, so quick presses add up.
    @State private var pendingSeek: Double?
    /// The last length the engine gave for this file. After Home, the rebuild comes back paused
    /// and the length can read 0 until play.
    @State private var knownDuration: Double = 0
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var scenePhase

    /// Siri Remote left and right seek this many seconds.
    private let seekStep: Double = 10

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            AetherPlayerSurface(engine: engine)
                .ignoresSafeArea()
            if !firstFrame {
                Color.black.ignoresSafeArea()
            }
            SubtitleOverlay(engine: engine, clock: engine.clock)
            VStack {
                HStack {
                    Spacer()
                    if firstFrame {
                        VStack(alignment: .trailing, spacing: 8) {
                            // The presented format, after the engine maps it to the panel.
                            Text(Self.mark(format))
                                .font(.headline.monospaced())
                            // The source format, shown only when the panel changed it.
                            if sourceFormat != format {
                                Text(Self.mark(sourceFormat))
                                    .font(.caption.monospaced())
                                    .strikethrough()
                            }
                        }
                    }
                }
                Spacer()
                HStack {
                    PositionLabel(engine: engine, clock: engine.clock, knownDuration: knownDuration)
                    Spacer()
                }
            }
            .padding(60)
            if let errorKind {
                VStack(spacing: 20) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle)
                    Text(errorKind)
                        .font(.caption.monospaced())
                }
            } else if awaitingDisplay || !firstFrame {
                ProgressView()
            }
        }
        .focusable()
        .focused($focused)
        .onAppear { focused = true }
        .onPlayPauseCommand { engine.togglePlayPause() }
        .onTapGesture { engine.togglePlayPause() }
        .onMoveCommand { direction in
            switch direction {
            case .left: seek(by: -seekStep)
            case .right: seek(by: seekStep)
            default: break
            }
        }
        .onExitCommand {
            // Final teardown: the panel returns to its default mode and, with
            // deactivatesAudioSessionOnStop, the engine releases the audio session.
            engine.stop()
            IdleTimer.set(playing: false)
            onClose?()
        }
        .onDisappear { IdleTimer.set(playing: false) }
        .onReceive(engine.$state) { newState in
            state = newState
            if newState == .playing { AudioSession.activate() }
            IdleTimer.set(playing: newState == .playing || newState == .seeking)
        }
        .onReceive(engine.$isSeeking) { if !$0 { pendingSeek = nil } }
        .onReceive(engine.$duration) { if $0 > 0 { knownDuration = $0 } }
        .onChange(of: scenePhase) { _, phase in
            // tvOS releases a video session at background entry (api.md, Background behaviour).
            // Back in the foreground, rebuild at the same position, paused; play is the viewer's press.
            guard phase == .active, engine.needsForegroundVideoRestore else { return }
            Task {
                engine.pause()
                _ = try? await engine.reloadAtCurrentPosition { $0.autoplay = false }
            }
        }
        .onReceive(engine.$videoFormat) { format = $0 }
        .onReceive(engine.$sourceVideoFormat) { sourceFormat = $0 }
        .onReceive(engine.$isAwaitingDisplaySwitch) { awaitingDisplay = $0 }
        .onReceive(engine.$hasFirstFrameReadyForDisplay) { firstFrame = $0 }
        .onReceive(engine.$errorInfo) { errorKind = $0?.kind.rawValue }
        .task(id: url) { await load() }
    }

    private func load() async {
        AudioSession.configure()
        var options = LoadOptions()
        // displayCriteriaOwner stays at its default, .engine.
        options.matchContentEnabled = Self.matchContentEnabled()
        options.preferredAudioLanguages = Self.preferredLanguages()
        options.preferredSubtitleLanguages = Self.subtitleLanguages()
        do {
            // load starts play on its own; no play() after it.
            try await engine.load(url: url, options: options)
        } catch is CancellationError {
            // A newer load replaced this one. Not a failure.
        } catch {
            // The failure also arrives on $errorInfo, which drives the mark.
        }
    }

    /// `seek(to:)` takes source-axis seconds; the clock is unified onto source PTS (api.md, Transport),
    /// so `clock.currentTime` is on the same axis. A press during a running seek adds to its target.
    private func seek(by delta: Double) {
        let base = pendingSeek ?? engine.seekTarget ?? engine.clock.currentTime
        var target = max(0, base + delta)
        let length = Self.length(engine: engine.duration, known: knownDuration)
        if length > 0 { target = min(target, max(0, length - 1)) }
        pendingSeek = target
        Task { await engine.seek(to: target) }
    }

    /// The engine's length, else the last one it gave.
    static func length(engine: Double, known: Double) -> Double {
        engine > 0 ? engine : known
    }

    static func mark(_ format: VideoFormat) -> String {
        switch format {
        case .sdr: "SDR"
        case .hdr10: "HDR10"
        case .hdr10Plus: "HDR10+"
        case .hlg: "HLG"
        case .dolbyVision: "DV"
        }
    }

    /// Mirror of the tvOS Match Content switch.
    static func matchContentEnabled() -> Bool {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first
        return window?.avDisplayManager.isDisplayCriteriaMatchingEnabled ?? true
    }

    static func preferredLanguages() -> [String] {
        Locale.preferredLanguages.compactMap { Locale(identifier: $0).language.languageCode?.identifier }
    }

    /// Subtitles stay off unless `subtitleLanguages` is set (comma list, for example `-subtitleLanguages en`).
    static func subtitleLanguages() -> [String] {
        (UserDefaults.standard.string(forKey: "subtitleLanguages") ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

/// Draws the text cues active at the displayed frame. Text cues only in this build.
struct SubtitleOverlay: View {
    @ObservedObject var engine: AetherEngine
    @ObservedObject var clock: PlaybackClock

    var body: some View {
        let now = clock.sourceTime
        let lines = engine.subtitleCues
            .filter { $0.startTime <= now && now < $0.endTime }
            .compactMap(Self.text)
        VStack {
            Spacer()
            if !lines.isEmpty {
                Text(lines.joined(separator: "\n"))
                    .font(.title2)
                    .multilineTextAlignment(.center)
                    .shadow(radius: 4)
                    .padding(.bottom, 120)
            }
        }
        .allowsHitTesting(false)
    }

    static func text(_ cue: SubtitleCue) -> String? {
        switch cue.body {
        case .text(let s): s
        case .richText(let runs): runs.map(\.text).joined()
        case .image: nil
        }
    }
}

struct PositionLabel: View {
    @ObservedObject var engine: AetherEngine
    @ObservedObject var clock: PlaybackClock
    let knownDuration: Double

    var body: some View {
        let length = PlayerView.length(engine: engine.duration, known: knownDuration)
        Text("\(Self.time(clock.currentTime)) / \(Self.time(length))")
            .font(.caption.monospacedDigit())
    }

    static func time(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "--:--" }
        let s = Int(seconds)
        return String(format: "%d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60)
    }
}

/// The audio session, as api.md "The audio session" prescribes for a host that mounts the bare
/// layer (AetherPlayerSurface) instead of an AVPlayerViewController.
enum AudioSession {
    /// Same category, mode and policy the engine declares on tvOS, so the engine keeps them.
    /// Not activated here: activating at launch pins the HDMI route (#24).
    static func configure() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, policy: .longFormAudio)
    }

    /// Active at playback, so tvOS negotiates the HDMI route then.
    static func activate() {
        try? AVAudioSession.sharedInstance().setActive(true)
    }
}

/// Screensaver off while playing, on otherwise.
@MainActor
enum IdleTimer {
    static func set(playing: Bool) {
        UIApplication.shared.isIdleTimerDisabled = playing
    }
}
