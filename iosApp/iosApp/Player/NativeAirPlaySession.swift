import AVFoundation
import Foundation

/// Main-queue owner for a single AVPlayer used only during native AirPlay.
final class NativeAirPlaySession {
    enum Failure { case unavailable, timedOut, playbackFailed }
    enum Event { case activated, disconnected, ended, intentChanged(Bool), playbackStateChanged, failed(Failure) }
    struct Track {
        let id: Int
        let name: String
        let language: String?
        let selected: Bool
    }

    let player = AVPlayer()
    var onEvent: ((Event) -> Void)?
    private enum Phase { case idle, loading, handingOff, active, terminating }
    private var phase = Phase.idle
    private var generation = UUID()
    private var hasVideo = false
    private var interrupted = false
    private var handoff: ((Double) -> (position: TimeInterval?, shouldPlay: Bool)?)?
    private var initialSeekComplete = false
    private var postStartTimeout: TimeInterval = 15
    private var preferredAudio: String?
    private var preferredSubtitle: String?
    private var playIntent: Bool?
    private var observations: [NSKeyValueObservation] = []
    private var notifications: [NSObjectProtocol] = []
    private var deadline: DispatchWorkItem?
    private var disconnectCheck: DispatchWorkItem?
    private var trackTask: Task<Void, Never>?
    private var audibleGroup: AVMediaSelectionGroup?
    private var legibleGroup: AVMediaSelectionGroup?

    static func configureVideoAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback || session.mode != .moviePlayback || session.routeSharingPolicy != .longFormVideo {
            try session.setCategory(.playback, mode: .moviePlayback, policy: .longFormVideo, options: [])
        }
        try session.setActive(true)
    }

    static var hasAirPlayAudioRoute: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .airPlay }
    }

    func start(url: URL, alternate: Bool, handoff: @escaping (Double) -> (position: TimeInterval?, shouldPlay: Bool)?) {
        dispatchPrecondition(condition: .onQueue(.main))
        stop()
        guard url.scheme?.lowercased() == "https", url.host != nil else {
            onEvent?(.failed(.unavailable))
            return
        }
        self.handoff = handoff
        postStartTimeout = alternate ? 7 : 15
        phase = .loading
        let id = generation
        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        player.allowsExternalPlayback = true

        observations.append(item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            DispatchQueue.main.async { [weak self, weak item] in
                guard let self, let item, self.generation == id, self.player.currentItem === item else { return }
                self.handleItemStatus(item)
            }
        })
        observations.append(item.observe(\.presentationSize, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async { [weak self, weak item] in
                guard let self, let item, self.generation == id, self.player.currentItem === item else { return }
                self.handleItemStatus(item)
            }
        })
        observations.append(player.observe(\.isExternalPlaybackActive, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == id else { return }
                self.handleExternalPlayback()
            }
        })
        observations.append(player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == id, self.phase == .active else { return }
                self.onEvent?(.playbackStateChanged)
            }
        })
        let center = NotificationCenter.default
        notifications.append(center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) {
            [weak self] _ in
            guard let self, self.generation == id else { return }
            if self.phase == .active { self.finish(.ended) }
            else { self.finish(.failed(.playbackFailed)) }
        })
        notifications.append(center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) {
            [weak self] _ in
            guard let self, self.generation == id else { return }
            self.finish(.failed(.playbackFailed))
        })
        notifications.append(center.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] event in
            guard let self, self.generation == id,
                  let raw = (event.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else { return }
            if reason == .oldDeviceUnavailable, !self.interrupted, !Self.hasAirPlayAudioRoute {
                if self.phase == .active { self.checkForDisconnect() }
                else if !self.player.isExternalPlaybackActive { self.finish(.disconnected) }
            }
        })
        notifications.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] event in
            guard let self, self.generation == id else { return }
            self.handleInterruption(event)
        })
        // Re-evaluate the video-capable policy even for a route picked before opening Nuvio.
        try? Self.configureVideoAudioSession()
        startDeadline(seconds: alternate ? 8 : 20)
        player.replaceCurrentItem(with: item)
        loadTrackGroups(for: item, generation: id)
    }

    func setPlaying(_ playing: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        playIntent = playing
        guard !interrupted, initialSeekComplete, phase == .active || phase == .handingOff else { return }
        if playing {
            player.play()
            if phase == .handingOff && deadline == nil { startDeadline(seconds: postStartTimeout) }
        } else {
            player.pause()
            if phase == .handingOff {
                deadline?.cancel()
                deadline = nil
            }
        }
        handleExternalPlayback()
    }

    func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        generation = UUID()
        phase = .idle
        deadline?.cancel()
        deadline = nil
        disconnectCheck?.cancel()
        disconnectCheck = nil
        trackTask?.cancel()
        trackTask = nil
        observations.removeAll()
        notifications.forEach { NotificationCenter.default.removeObserver($0) }
        notifications.removeAll()
        player.pause()
        player.currentItem?.cancelPendingSeeks()
        player.replaceCurrentItem(with: nil)
        audibleGroup = nil
        legibleGroup = nil
        handoff = nil
        playIntent = nil
        preferredAudio = nil
        preferredSubtitle = nil
        initialSeekComplete = false
        hasVideo = false
        interrupted = false
    }

    func tracks(_ characteristic: AVMediaCharacteristic) -> [Track] {
        dispatchPrecondition(condition: .onQueue(.main))
        guard let item = player.currentItem, let group = group(for: characteristic) else { return [] }
        let selected = item.currentMediaSelection.selectedMediaOption(in: group)
        return group.options.enumerated().map { index, option in
            Track(id: index, name: option.displayName,
                  language: option.extendedLanguageTag ?? option.locale?.identifier,
                  selected: selected === option)
        }
    }

    func selectTrack(_ id: Int?, for characteristic: AVMediaCharacteristic) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard let item = player.currentItem, let group = group(for: characteristic) else { return }
        if let id {
            guard group.options.indices.contains(id) else { return }
            item.select(group.options[id], in: group)
        } else if group.allowsEmptySelection {
            item.select(nil, in: group)
        }
    }

    func applyPreferredLanguages(audio: String?, subtitle: String?) {
        preferredAudio = audio
        preferredSubtitle = subtitle
        selectPreferredTracksIfAvailable()
    }

    private func selectPreferredTracksIfAvailable() {
        for (kind, language) in [(AVMediaCharacteristic.audible, preferredAudio), (.legible, preferredSubtitle)] {
            guard let language, let group = group(for: kind), let item = player.currentItem else { continue }
            let normalized = AirPlaySource.languageKey(language)
            guard !normalized.isEmpty else { continue }
            let matches = group.options.filter {
                AirPlaySource.languageKey($0.extendedLanguageTag ?? $0.locale?.identifier ?? "") == normalized
            }
            if matches.count == 1 { item.select(matches[0], in: group) }
        }
        if audibleGroup != nil { preferredAudio = nil }
        if legibleGroup != nil { preferredSubtitle = nil }
    }

    private func group(for characteristic: AVMediaCharacteristic) -> AVMediaSelectionGroup? {
        switch characteristic {
        case .audible: return audibleGroup
        case .legible: return legibleGroup
        default: return nil
        }
    }

    private func loadTrackGroups(for item: AVPlayerItem, generation id: UUID) {
        trackTask = Task { @MainActor [weak self, weak item] in
            guard let item else { return }
            async let audible = try? item.asset.loadMediaSelectionGroup(for: .audible)
            async let legible = try? item.asset.loadMediaSelectionGroup(for: .legible)
            let groups = await (audible, legible)
            guard !Task.isCancelled, let self, self.generation == id,
                  self.player.currentItem === item else { return }
            self.audibleGroup = groups.0
            self.legibleGroup = groups.1
            self.selectPreferredTracksIfAvailable()
        }
    }

    private func handleItemStatus(_ item: AVPlayerItem) {
        switch item.status {
        case .failed:
            finish(.failed(.playbackFailed))
        case .readyToPlay:
            guard phase == .loading, let takeSnapshot = handoff else { return }
            // An audio-only HLS feed must never be treated as successful video AirPlay.
            // Adaptive-video metadata may arrive after readyToPlay; observe it until deadline.
            let size = item.presentationSize
            hasVideo = (size.width > 0 && size.height > 0)
                || item.tracks.contains { $0.isEnabled && $0.assetTrack?.mediaType == .video }
            guard hasVideo else { return }
            // The chosen video route may appear in AVPlayer only after it sends media.
            let id = generation
            handoff = nil
            phase = .handingOff
            guard let snapshot = takeSnapshot(item.duration.seconds) else {
                if generation == id { finish(.failed(.unavailable)) }
                return
            }
            guard generation == id, phase == .handingOff else { return }
            playIntent = snapshot.shouldPlay

            let begin: () -> Void = { [weak self] in
                guard let self, self.generation == id, self.phase == .handingOff else { return }
                self.initialSeekComplete = true
                self.deadline?.cancel()
                self.deadline = nil
                self.setPlaying(self.playIntent ?? false)
            }
            let duration = item.duration.seconds
            if let seconds = AirPlaySource.resumePosition(snapshot.position, duration: duration) {
                let position = CMTime(seconds: seconds, preferredTimescale: 600)
                player.seek(to: position, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.generation == id, self.phase == .handingOff else { return }
                        if finished { begin() } else { self.finish(.failed(.playbackFailed)) }
                    }
                }
            } else {
                begin()
            }
        case .unknown: break
        @unknown default: break
        }
    }

    private func handleInterruption(_ notification: Notification) {
        guard let raw = (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            if phase == .loading || (phase == .handingOff && !initialSeekComplete) {
                finish(.disconnected)
                return
            }
            interrupted = true
            disconnectCheck?.cancel()
            disconnectCheck = nil
            deadline?.cancel()
            deadline = nil
            player.pause()
        case .ended:
            guard interrupted else { return }
            interrupted = false
            let raw = (notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? NSNumber)?.uintValue ?? 0
            let shouldPlay = AVAudioSession.InterruptionOptions(rawValue: raw).contains(.shouldResume) && playIntent == true
            onEvent?(.intentChanged(shouldPlay))
            setPlaying(shouldPlay)
        @unknown default:
            break
        }
    }

    private func handleExternalPlayback() {
        guard !interrupted else { return }
        guard phase == .handingOff || phase == .active else { return }
        if player.isExternalPlaybackActive {
            disconnectCheck?.cancel()
            disconnectCheck = nil
            guard phase == .handingOff, initialSeekComplete, hasVideo else { return }
            phase = .active
            deadline?.cancel()
            deadline = nil
            onEvent?(.activated)
        } else if phase == .active {
            checkForDisconnect()
        }
    }

    private func checkForDisconnect() {
        guard phase == .active, disconnectCheck == nil else { return }
        let id = generation
        let check = DispatchWorkItem { [weak self] in
            guard let self, self.generation == id, self.phase == .active else { return }
            self.disconnectCheck = nil
            if !self.player.isExternalPlaybackActive { self.finish(.disconnected) }
        }
        disconnectCheck = check
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: check)
    }

    private func startDeadline(seconds: TimeInterval) {
        deadline?.cancel()
        let id = generation
        let check = DispatchWorkItem { [weak self] in
            guard let self, self.generation == id,
                  self.phase == .loading || self.phase == .handingOff else { return }
            self.finish(.failed(.timedOut))
        }
        deadline = check
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: check)
    }

    private func finish(_ event: Event) {
        guard phase != .idle, phase != .terminating else { return }
        let id = generation
        phase = .terminating
        player.pause()
        onEvent?(event) // Bridge may still sample the item's last position here.
        if generation == id { stop() }
    }

    deinit {
        deadline?.cancel()
        disconnectCheck?.cancel()
        trackTask?.cancel()
        notifications.forEach { NotificationCenter.default.removeObserver($0) }
    }
}
