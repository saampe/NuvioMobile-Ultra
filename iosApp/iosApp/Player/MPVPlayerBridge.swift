import Foundation
import UIKit
#if targetEnvironment(simulator)
import GLKit
import OpenGLES
import Darwin
#endif
import AVFoundation
import AVKit
import Libmpv
import ComposeApp

// MARK: - Player Bridge Implementation (Kotlin protocol conformance)

final class MPVPlayerBridgeImpl: NSObject, NuvioPlayerBridge {

    private var playerVC: MPVPlayerViewController?

    func createPlayerViewController() -> UIViewController {
        return ensurePlayerViewController()
    }

    private func ensurePlayerViewController() -> MPVPlayerViewController {
        if let playerVC { return playerVC }
        let vc = MPVPlayerViewController()
        self.playerVC = vc
        return vc
    }

    func setAirPlayAlternativeUrls(sourceUrl: String, contentKey: String, urls: [String]) {
        ensurePlayerViewController().setAirPlayAlternativeUrls(sourceUrl: sourceUrl, contentKey: contentKey, urls: urls)
    }

    func loadFile(url: String) { ensurePlayerViewController().loadFile(url) }
    func loadFileWithAudio(
        videoUrl: String, audioUrl: String?, headersJson: String?, subtitlesJson: String?,
        airPlayContentKey: String, airPlayResumePositionMs: Int64, airPlayResumeFraction: Float, airPlayIsLive: Bool
    ) {
        ensurePlayerViewController().loadFile(
            videoUrl,
            audioUrl: audioUrl,
            requestHeaders: parseRequestHeaders(headersJson),
            subtitles: parseSubtitles(subtitlesJson),
            airPlayContentKey: airPlayContentKey, airPlayResumePositionMs: airPlayResumePositionMs,
            airPlayResumeFraction: airPlayResumeFraction, airPlayIsLive: airPlayIsLive
        )
    }

    private func parseSubtitles(_ json: String?) -> [PluginSubtitle] {
        guard
            let json,
            let data = json.data(using: .utf8),
            let raw = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        else {
            return []
        }
        return raw.compactMap { dict in
            guard let url = dict["url"] as? String else { return nil }
            return PluginSubtitle(
                url: url,
                language: dict["language"] as? String ?? "Unknown",
                name: dict["name"] as? String,
                headers: dict["headers"] as? [String: String]
            )
        }
    }

    func play() { playerVC?.playPlayback() }
    func pause() { playerVC?.pausePlayback() }
    func seekTo(positionMs: Int64) { playerVC?.seekToMs(positionMs) }
    func seekBy(offsetMs: Int64) { playerVC?.seekByMs(offsetMs) }
    func retry() { playerVC?.retryPlayback() }
    func updateNowPlayingMetadata(
        title: String,
        subtitle: String?,
        artworkUrl: String?
    ) {
        ensurePlayerViewController().updateNowPlayingMetadata(
            title: title,
            subtitle: subtitle,
            artworkUrl: artworkUrl
        )
    }
    func clearNowPlayingInfo() { playerVC?.clearNowPlayingInfo() }
    func configureVideoOutput(
        hardwareDecoder: String,
        targetColorspaceHint: Bool,
        toneMapping: String,
        hdrComputePeak: Bool,
        targetPrimaries: String,
        targetTransfer: String,
        extendedDynamicRange: Bool,
        deband: Bool,
        interpolation: Bool,
        brightness: Int32,
        contrast: Int32,
        saturation: Int32,
        gamma: Int32
    ) {
        playerVC?.configureVideoOutput(
            hardwareDecoder: hardwareDecoder,
            targetColorspaceHint: targetColorspaceHint,
            toneMapping: toneMapping,
            hdrComputePeak: hdrComputePeak,
            targetPrimaries: targetPrimaries,
            targetTransfer: targetTransfer,
            extendedDynamicRange: extendedDynamicRange,
            deband: deband,
            interpolation: interpolation,
            brightness: Int(brightness),
            contrast: Int(contrast),
            saturation: Int(saturation),
            gamma: Int(gamma)
        )
    }
    func configureAudioOutput(audioOutput: String) {
        playerVC?.configureAudioOutput(audioOutput: audioOutput)
    }
    func configureStreamCache(directory: String?) {
        ensurePlayerViewController().configureStreamCache(directory: directory)
    }
    func setPlaybackSpeed(speed: Float) { playerVC?.setSpeed(speed) }
    func setMuted(muted: Bool) { playerVC?.setMuted(muted) }
    func setVolumeBoost(multiplier: Float) { playerVC?.setVolumeBoost(multiplier) }
    func setEmbeddedPreviewMode(enabled: Bool) { ensurePlayerViewController().setEmbeddedPreviewMode(enabled) }
    func setResizeMode(mode: Int32) { playerVC?.setResize(Int(mode)) }
    func syncVideoSurfaceLayout(width: Double, height: Double) {
        playerVC?.syncVideoSurfaceLayout(size: CGSize(width: width, height: height))
    }

    // Audio tracks
    func getAudioTrackCount() -> Int32 { Int32(playerVC?.playerTracks(.audible).count ?? 0) }
    func getAudioTrackIndex(at: Int32) -> Int32 {
        guard at >= 0, let t = playerVC?.playerTracks(.audible), Int(at) < t.count else { return 0 }
        return Int32(t[Int(at)].index)
    }
    func getAudioTrackId(at: Int32) -> String {
        guard at >= 0, let t = playerVC?.playerTracks(.audible), Int(at) < t.count else { return "0" }
        return "\(t[Int(at)].id)"
    }
    func getAudioTrackLabel(at: Int32) -> String {
        guard at >= 0, let t = playerVC?.playerTracks(.audible), Int(at) < t.count else { return "" }
        return t[Int(at)].title
    }
    func getAudioTrackLang(at: Int32) -> String {
        guard at >= 0, let t = playerVC?.playerTracks(.audible), Int(at) < t.count else { return "" }
        return t[Int(at)].lang
    }
    func isAudioTrackSelected(at: Int32) -> Bool {
        guard at >= 0, let t = playerVC?.playerTracks(.audible), Int(at) < t.count else { return false }
        return t[Int(at)].selected
    }

    // Subtitle tracks
    func getSubtitleTrackCount() -> Int32 { Int32(playerVC?.playerTracks(.legible).count ?? 0) }
    func getSubtitleTrackIndex(at: Int32) -> Int32 {
        guard at >= 0, let t = playerVC?.playerTracks(.legible), Int(at) < t.count else { return 0 }
        return Int32(t[Int(at)].index)
    }
    func getSubtitleTrackId(at: Int32) -> String {
        guard at >= 0, let t = playerVC?.playerTracks(.legible), Int(at) < t.count else { return "0" }
        return "\(t[Int(at)].id)"
    }
    func getSubtitleTrackLabel(at: Int32) -> String {
        guard at >= 0, let t = playerVC?.playerTracks(.legible), Int(at) < t.count else { return "" }
        return t[Int(at)].title
    }
    func getSubtitleTrackLang(at: Int32) -> String {
        guard at >= 0, let t = playerVC?.playerTracks(.legible), Int(at) < t.count else { return "" }
        return t[Int(at)].lang
    }
    func isSubtitleTrackSelected(at: Int32) -> Bool {
        guard at >= 0, let t = playerVC?.playerTracks(.legible), Int(at) < t.count else { return false }
        return t[Int(at)].selected
    }

    func selectAudioTrack(trackId: Int32) { playerVC?.selectAudio(Int(trackId)) }
    func selectSubtitleTrack(trackId: Int32) { playerVC?.selectSubtitle(Int(trackId)) }
    func setSubtitleUrl(url: String) { playerVC?.addSubtitleUrl(url) }
    func clearExternalSubtitle() { playerVC?.removeExternalSubtitles() }
    func clearExternalSubtitleAndSelect(trackId: Int32) { playerVC?.removeExternalSubtitlesAndSelect(Int(trackId)) }
    func setSubtitleDelayMs(delayMs: Int32) { playerVC?.setSubtitleDelayMs(Int(delayMs)) }
    func applySubtitleStyle(
        textColor: String,
        backgroundColor: String,
        outlineColor: String,
        outlineSize: Float,
        shadowOffset: Float,
        bold: Bool,
        fontSize: Float,
        fontFamily: String,
        fontDirectory: String?,
        subPos: Int32
    ) {
        playerVC?.applySubtitleStyle(
            textColor: textColor,
            backgroundColor: backgroundColor,
            outlineColor: outlineColor,
            outlineSize: outlineSize,
            shadowOffset: shadowOffset,
            bold: bold,
            fontSize: fontSize,
            fontFamily: fontFamily,
            fontDirectory: fontDirectory,
            subPos: Int(subPos)
        )
    }

    // State - refreshes position from mpv on each call (polled from Kotlin every 250ms)
    func getIsLoading() -> Bool { playerVC?.refreshPlaybackState(); return playerVC?.isPlayerLoading ?? true }
    func getIsPlaying() -> Bool { return playerVC?.isPlayerPlaying ?? false }
    func getIsEnded() -> Bool { return playerVC?.isPlayerEnded ?? false }
    func getDurationMs() -> Int64 { return playerVC?.durationMs ?? 0 }
    func getPositionMs() -> Int64 { return playerVC?.positionMs ?? 0 }
    func getBufferedMs() -> Int64 { return playerVC?.bufferedMs ?? 0 }
    func getPlaybackSpeed() -> Float { playerVC?.currentSpeed ?? 1.0 }
    func getVideoWidth() -> Int32 { Int32(playerVC?.currentVideoWidth ?? 0) }
    func getVideoHeight() -> Int32 { Int32(playerVC?.currentVideoHeight ?? 0) }
    func getErrorMessage() -> String {
        guard let playerVC, !playerVC.airPlayMasksLocalError else { return "" }
        return playerVC.currentErrorMessage
    }

    func destroy() {
        playerVC?.destroyOrDetachAirPlay()
        playerVC = nil
    }

    private func parseRequestHeaders(_ headersJson: String?) -> [String: String] {
        guard
            let headersJson,
            !headersJson.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            let data = headersJson.data(using: .utf8),
            let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return [:]
        }

        var headers: [String: String] = [:]
        headers.reserveCapacity(raw.count)
        raw.forEach { key, value in
            guard let headerValue = value as? String else { return }
            headers[key] = headerValue
        }
        return headers
    }
}

struct PluginSubtitle {
    let url: String
    let language: String
    let name: String?
    let headers: [String: String]?
}

// MARK: - Track Info

struct TrackInfo {
    let index: Int
    let id: Int
    let type: String
    let title: String
    let lang: String
    let selected: Bool
}

private struct PendingLoadRequest {
    let urlString: String
    let audioUrl: String?
    let requestHeaders: [String: String]
    let subtitles: [PluginSubtitle]
    let airPlayContentKey: String
    let airPlayResumePositionMs: Int64
    let airPlayResumeFraction: Float
    let airPlayIsLive: Bool
    let queuedAtUptime: TimeInterval
}

#if targetEnvironment(simulator)
private final class MpvGLView: GLKView {
    weak var playerViewController: MPVPlayerViewController?

    override func draw(_ rect: CGRect) {
        playerViewController?.renderFrame()
    }
}
#endif

// MARK: - MPV Player View Controller

final class MPVPlayerViewController: UIViewController {

    private static let defaultAudioOutput = "audiounit"
#if targetEnvironment(simulator)
    private static let mpvRenderUpdateFrameFlag: UInt64 = 1
    private static let openGLESHandle = dlopen("/System/Library/Frameworks/OpenGLES.framework/OpenGLES", RTLD_LAZY)
#endif

    private struct CachedNowPlayingMetadata {
        let title: String
        let subtitle: String?
        let artworkUrl: String?
    }

    private let errorStateLock = NSLock()
#if targetEnvironment(simulator)
    private let glContext: EAGLContext = EAGLContext(api: .openGLES3) ?? EAGLContext(api: .openGLES2)!
    private lazy var glView: MpvGLView = {
        let view = MpvGLView(frame: .zero, context: glContext)
        view.playerViewController = self
        view.drawableColorFormat = .RGBA8888
        view.drawableDepthFormat = .format24
        view.drawableStencilFormat = .format8
        view.drawableMultisample = .multisampleNone
        view.enableSetNeedsDisplay = false
        view.isOpaque = true
        view.backgroundColor = .black
        return view
    }()
    private var mpvRenderContext: OpaquePointer?
    private var renderPending = false
    private var forceNextRender = false
    private var displayLink: CADisplayLink?
    private var renderAttemptCount = 0
    private var successfulRenderCount = 0
    private var hasLoggedDrawableSize = false
#else
    private var metalLayer = MetalLayer()
    private var lastAppliedDrawableSize: CGSize = .zero
#endif
    private var externallyManagedViewSize: CGSize?
    private var pendingSurfaceLayoutWorkItems: [DispatchWorkItem] = []
    private var pendingLoadRequest: PendingLoadRequest?
    private var pendingLoadRetryWorkItem: DispatchWorkItem?
    private var mpv: OpaquePointer?
    private var cachedNowPlayingMetadata: CachedNowPlayingMetadata?
    private var nowPlayingInstance: PlayerNowPlayingController?
    private var nowPlayingController: PlayerNowPlayingController {
        if let nowPlayingInstance { return nowPlayingInstance }
        let controller = PlayerNowPlayingController(owner: self)
        nowPlayingInstance = controller
        return controller
    }
    private lazy var eventQueue = DispatchQueue(label: "mpv-events", qos: .userInitiated)
    private var eventPlaylistEntryId: Int64? // accessed only on eventQueue
    private var recentPlaybackLogs: [String] = []
    private var activeRequestHeaders: [String: String] = [:]
    private var hasLoadedCurrentFile: Bool = false

    // Only the foreground, full-size MPV surface may own an AirPlay session.
    fileprivate static weak var currentAirPlayOwner: MPVPlayerViewController?
    // A confirmed external session may outlive Compose's player screen.
    private static var detachedAirPlayOwner: MPVPlayerViewController?
    private var detachedTimeObserver: Any?
    private var isDetachedFromPlayerUI = false
    private var suppressedMPVPlayIntent: Bool?
    private var airPlayAttemptQueue = [URL]()
    private var triedAirPlayURLs = Set<URL>()
    private var airPlayAlternatives = [URL]()
    private var alternativesSource: String?
    private var alternativesContentKey: String?
    private var initialAirPlayResumePending = false
    private var activeLoadURL: String?
    private var activeLoadRequest: PendingLoadRequest?
    private var mpvLoadGeneration = UUID()
    private var activeAttemptIsAlternate = false
    private var mpvParkedTracks: (audio: String, subtitle: String)?
    private var pendingRestore: AirPlayLocalReturn?
    private var mpvIsParkedForAirPlay = false
    private var nativeOriginalDuration: Double?
    private var airPlaySource: URL?
    private var nativeAirPlay: NativeAirPlaySession?
    private var airPlayAttempted = false
    private var airPlayPickerPresenting = false
    private var nativeOwnsPlayback = false
    private var nativeExternalActive = false
    private var nativeWantsPlay = false
    private var nativeEnded = false
    private var nativeRate: Float = 1
    private var suspendedNativePlayIntent: Bool?
    private var airPlayStatusLabel: UILabel?
    private var airPlayStatusTimeout: DispatchWorkItem?
    fileprivate var airPlayOwnsTransport: Bool { nativeOwnsPlayback || nativeEnded }
    fileprivate var airPlayMasksLocalError: Bool {
        airPlayOwnsTransport || (suppressedMPVPlayIntent != nil && NativeAirPlaySession.hasAirPlayAudioRoute)
    }

    // Cached track lists
    var audioTracks: [TrackInfo] = []
    var subtitleTracks: [TrackInfo] = []
    private var embeddedPreviewMode: Bool = false

    // State (polled from Kotlin every 250ms)
    var isPlayerLoading: Bool = true
    var isPlayerPlaying: Bool = false
    var isPlayerEnded: Bool = false
    var durationMs: Int64 = 0
    var positionMs: Int64 = 0
    var bufferedMs: Int64 = 0
    var currentSpeed: Float = 1.0
    var currentVideoWidth: Int {
        let width = getInt("video-out-params/w")
        return width > 0 ? width : getInt("video-params/w")
    }
    var currentVideoHeight: Int {
        let height = getInt("video-out-params/h")
        return height > 0 ? height : getInt("video-params/h")
    }
    var currentErrorMessage: String {
        errorStateLock.lock()
        defer { errorStateLock.unlock() }
        return _currentErrorMessage ?? ""
    }
    private var _currentErrorMessage: String?

    override var canBecomeFirstResponder: Bool {
        true
    }

    override var prefersHomeIndicatorAutoHidden: Bool {
        !embeddedPreviewMode
    }

    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge {
        embeddedPreviewMode ? [] : [.bottom, .left, .right]
    }

    override var prefersStatusBarHidden: Bool {
        !embeddedPreviewMode
    }

    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation {
        .fade
    }

    // MARK: - Lifecycle

    override func loadView() {
#if targetEnvironment(simulator)
        view = glView
#else
        super.loadView()
#endif
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.layer.masksToBounds = true

#if targetEnvironment(simulator)
        view.isOpaque = true
        EAGLContext.setCurrent(glContext)
#else
        metalLayer.contentsGravity = .resize
        metalLayer.contentsScale = view.window?.screen.nativeScale ?? UIScreen.main.nativeScale
        metalLayer.framebufferOnly = true
        metalLayer.backgroundColor = UIColor.black.cgColor
        metalLayer.wantsExtendedDynamicRangeContent = true
        metalLayer.anchorPoint = CGPoint(x: 0, y: 0)
        metalLayer.position = .zero
        view.layer.addSublayer(metalLayer)
        layoutMetalLayer()
#endif

        setupMpv()
        activateAudioSessionForPlayback()
        setupNotifications()
        refreshImmersiveSystemUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshImmersiveSystemUI()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutMetalLayer()
        attemptStartPendingLoad()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        refreshImmersiveSystemUI()
        becomeFirstResponder()
        UIApplication.shared.beginReceivingRemoteControlEvents()
        publishCachedNowPlayingInfoIfNeeded()
        syncVideoSurfaceLayout()
        attemptStartPendingLoad()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        syncVideoSurfaceLayout()
        refreshImmersiveSystemUI()
        attemptStartPendingLoad()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)

        syncVideoSurfaceLayoutNow(scheduleDeferredPasses: false)
        coordinator.animate(alongsideTransition: { [weak self] _ in
            self?.syncVideoSurfaceLayoutNow(scheduleDeferredPasses: false)
        }, completion: { [weak self] _ in
            self?.syncVideoSurfaceLayout()
            self?.attemptStartPendingLoad()
        })
    }

    func syncVideoSurfaceLayout(size: CGSize) {
        if Thread.isMainThread {
            syncVideoSurfaceLayoutNow(size: size, scheduleDeferredPasses: true)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.syncVideoSurfaceLayoutNow(size: size, scheduleDeferredPasses: true)
            }
        }
    }

    private func syncVideoSurfaceLayout() {
        if Thread.isMainThread {
            syncVideoSurfaceLayoutNow(size: nil, scheduleDeferredPasses: true)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.syncVideoSurfaceLayoutNow(size: nil, scheduleDeferredPasses: true)
            }
        }
    }

    private func syncVideoSurfaceLayoutNow(size: CGSize? = nil, scheduleDeferredPasses: Bool) {
        guard isViewLoaded else { return }
        if let size, size.width > 1, size.height > 1 {
            externallyManagedViewSize = size
            applyExternallyManagedViewSize(size)
        }
        view.setNeedsLayout()
        view.layoutIfNeeded()
        layoutMetalLayer()

        if scheduleDeferredPasses {
            scheduleDeferredSurfaceLayoutPasses()
        }
    }

    private func scheduleDeferredSurfaceLayoutPasses() {
        pendingSurfaceLayoutWorkItems.forEach { $0.cancel() }
        pendingSurfaceLayoutWorkItems.removeAll(keepingCapacity: true)

        [0.0, 0.05, 0.15, 0.35].forEach { delay in
            let workItem = DispatchWorkItem { [weak self] in
                self?.syncVideoSurfaceLayoutNow(scheduleDeferredPasses: false)
            }
            pendingSurfaceLayoutWorkItems.append(workItem)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        }
    }

    private func applyExternallyManagedViewSize(_ size: CGSize) {
        let targetBounds = CGRect(origin: .zero, size: size)
        if view.bounds != targetBounds {
            view.bounds = targetBounds
        }

        var targetFrame = view.frame
        if targetFrame.size != size {
            targetFrame.size = size
            view.frame = targetFrame
        }
    }

    private func layoutMetalLayer() {
#if targetEnvironment(simulator)
        scheduleRender(force: true)
#else
        let bounds = CGRect(origin: .zero, size: externallyManagedViewSize ?? view.bounds.size)
        guard bounds.width > 1, bounds.height > 1 else { return }

        let scale = view.window?.screen.nativeScale ?? UIScreen.main.nativeScale
        let drawableSize = CGSize(
            width: (bounds.width * scale).rounded(.toNearestOrAwayFromZero),
            height: (bounds.height * scale).rounded(.toNearestOrAwayFromZero)
        )

        let proposedBounds = CGRect(origin: .zero, size: bounds.size)
        guard metalLayer.contentsScale != scale || metalLayer.position != .zero
            || metalLayer.bounds != proposedBounds || drawableSize != lastAppliedDrawableSize else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        metalLayer.contentsScale = scale
        metalLayer.position = .zero
        metalLayer.bounds = proposedBounds
        if drawableSize != lastAppliedDrawableSize {
            // mpv's moltenvk context polls drawableSize and resizes its swapchain.
            metalLayer.drawableSize = drawableSize
            lastAppliedDrawableSize = drawableSize
        }
        CATransaction.commit()
#endif
    }

    // MARK: - MPV Setup

    private func setupMpv() {
        mpv = mpv_create()
        guard mpv != nil else {
            print("[MPV] Failed to create mpv instance")
            return
        }

        checkError(mpv_request_log_messages(mpv, "warn"))

#if targetEnvironment(simulator)
        checkError(mpv_set_option_string(mpv, "vo", "libmpv"))
        checkError(mpv_set_option_string(mpv, "hwdec", "no"))
#else
        var layerPointer = Int64(Int(bitPattern: Unmanaged.passUnretained(metalLayer).toOpaque()))
        checkError(mpv_set_option(mpv, "wid", MPV_FORMAT_INT64, &layerPointer))
        checkError(mpv_set_option_string(mpv, "vo", "gpu-next"))
        checkError(mpv_set_option_string(mpv, "gpu-api", "vulkan"))
        checkError(mpv_set_option_string(mpv, "gpu-context", "moltenvk"))
        checkError(mpv_set_option_string(mpv, "hwdec", "videotoolbox"))
#endif
        checkError(mpv_set_option_string(mpv, "vd-lavc-dr", "no"))
        checkError(mpv_set_option_string(mpv, "ao", Self.defaultAudioOutput))
        checkError(mpv_set_option_string(mpv, "audio-channels", "auto"))
        checkError(mpv_set_option_string(mpv, "audio-fallback-to-null", "yes"))
#if !targetEnvironment(simulator)
        checkError(mpv_set_option_string(mpv, "vulkan-swap-mode", "fifo"))
        checkError(mpv_set_option_string(mpv, "vulkan-queue-count", "1"))
        checkError(mpv_set_option_string(mpv, "vulkan-async-compute", "no"))
        checkError(mpv_set_option_string(mpv, "vulkan-async-transfer", "no"))
        checkError(mpv_set_option_string(mpv, "vulkan-disable-interop", "yes"))
#endif
        checkError(mpv_set_option_string(mpv, "video-rotate", "no"))
        checkError(mpv_set_option_string(mpv, "subs-match-os-language", "yes"))
        checkError(mpv_set_option_string(mpv, "subs-fallback", "yes"))
        checkError(mpv_set_option_string(mpv, "keep-open", "yes"))
#if targetEnvironment(simulator)
        checkError(mpv_set_option_string(mpv, "target-colorspace-hint", "no"))
        checkError(mpv_set_option_string(mpv, "tone-mapping", "auto"))
        checkError(mpv_set_option_string(mpv, "hdr-compute-peak", "no"))
#else
        checkError(mpv_set_option_string(mpv, "target-colorspace-hint", "yes"))
        checkError(mpv_set_option_string(mpv, "tone-mapping", "auto"))
        checkError(mpv_set_option_string(mpv, "hdr-compute-peak", "yes"))
#endif

        checkError(mpv_initialize(mpv))
#if targetEnvironment(simulator)
        setupMpvRenderContext()
#endif

        // Observe properties
        mpv_observe_property(mpv, 0, "pause", MPV_FORMAT_FLAG)
        mpv_observe_property(mpv, 0, "paused-for-cache", MPV_FORMAT_FLAG)
        mpv_observe_property(mpv, 0, "core-idle", MPV_FORMAT_FLAG)
        mpv_observe_property(mpv, 0, "eof-reached", MPV_FORMAT_FLAG)
        mpv_observe_property(mpv, 0, "seeking", MPV_FORMAT_FLAG)
        mpv_observe_property(mpv, 0, "track-list/count", MPV_FORMAT_INT64)

        mpv_set_wakeup_callback(mpv, { ctx in
            let vc = unsafeBitCast(ctx, to: MPVPlayerViewController.self)
            vc.readEvents()
        }, UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque()))
    }

#if targetEnvironment(simulator)
    private func setupMpvRenderContext() {
        guard mpv != nil else { return }
        EAGLContext.setCurrent(glContext)

        let apiName = MPV_RENDER_API_TYPE_OPENGL as NSString
        let api = UnsafeMutableRawPointer(mutating: apiName.utf8String)
        var initParams = mpv_opengl_init_params(
            get_proc_address: { _, name in
                MPVPlayerViewController.getProcAddress(name)
            },
            get_proc_address_ctx: nil
        )

        withUnsafeMutablePointer(to: &initParams) { initParamsPointer in
            var params = [
                mpv_render_param(type: MPV_RENDER_PARAM_API_TYPE, data: api),
                mpv_render_param(type: MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, data: initParamsPointer),
                mpv_render_param()
            ]
            let status = mpv_render_context_create(&mpvRenderContext, mpv, &params)
            checkError(status)
            NSLog("[NuvioMPV] simulator render_context_create status=%d created=%@", status, self.mpvRenderContext == nil ? "false" : "true")
        }

        guard mpvRenderContext != nil else { return }
        mpv_render_context_set_update_callback(
            mpvRenderContext,
            { ctx in
                let vc = unsafeBitCast(ctx, to: MPVPlayerViewController.self)
                vc.scheduleRender()
            },
            UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        )
    }

    private func startRenderPump() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(displayLinkDidFire))
        if #available(iOS 15.0, *) {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
        } else {
            link.preferredFramesPerSecond = 30
        }
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopRenderPump() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func displayLinkDidFire() {
        guard mpvRenderContext != nil else {
            stopRenderPump()
            return
        }
        if !isPlayerPlaying && !isPlayerLoading {
            stopRenderPump()
            return
        }
        scheduleRender()
    }

    private func scheduleRender(force: Bool = false) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.mpvRenderContext != nil else { return }
            self.forceNextRender = self.forceNextRender || force
            guard !self.renderPending else { return }
            self.renderPending = true
            self.glView.display()
        }
    }

    fileprivate func renderFrame() {
        renderPending = false
        guard let renderContext = mpvRenderContext else { return }
        let shouldForceRender = forceNextRender
        forceNextRender = false
        EAGLContext.setCurrent(glContext)
        glView.bindDrawable()

        let width = Int32(glView.drawableWidth)
        let height = Int32(glView.drawableHeight)
        guard width > 1, height > 1 else { return }
        if !hasLoggedDrawableSize {
            hasLoggedDrawableSize = true
            NSLog("[NuvioMPV] simulator drawable size=%dx%d", width, height)
        }

        let updateFlags = mpv_render_context_update(renderContext)
        let hasFrameUpdate = (updateFlags & Self.mpvRenderUpdateFrameFlag) != 0
        let canRedrawLastFrame = shouldForceRender && successfulRenderCount > 0
        guard hasFrameUpdate || canRedrawLastFrame else { return }

        glViewport(0, 0, width, height)

        var framebuffer: GLint = 0
        glGetIntegerv(GLenum(GL_FRAMEBUFFER_BINDING), &framebuffer)
        var fbo = mpv_opengl_fbo(
            fbo: Int32(framebuffer),
            w: width,
            h: height,
            internal_format: 0
        )
        var flipY: CInt = 1
        var blockForTargetTime: CInt = 0
        var renderStatus: CInt = 0

        withUnsafeMutablePointer(to: &fbo) { fboPointer in
            withUnsafeMutablePointer(to: &flipY) { flipPointer in
                withUnsafeMutablePointer(to: &blockForTargetTime) { blockPointer in
                    var params = [
                        mpv_render_param(type: MPV_RENDER_PARAM_OPENGL_FBO, data: fboPointer),
                        mpv_render_param(type: MPV_RENDER_PARAM_FLIP_Y, data: flipPointer),
                        mpv_render_param(type: MPV_RENDER_PARAM_BLOCK_FOR_TARGET_TIME, data: blockPointer),
                        mpv_render_param()
                    ]
                    let status = mpv_render_context_render(renderContext, &params)
                    renderStatus = status
                    renderAttemptCount += 1
                    if status >= 0 {
                        successfulRenderCount += 1
                    }
                    if renderAttemptCount <= 5 || status < 0 {
                        NSLog(
                            "[NuvioMPV] simulator render status=%d attempts=%d success=%d fbo=%d updateFlags=%llu forced=%@",
                            status,
                            renderAttemptCount,
                            successfulRenderCount,
                            framebuffer,
                            updateFlags,
                            shouldForceRender ? "true" : "false"
                        )
                    }
                }
            }
        }

        if renderStatus >= 0 {
            glFlush()
            mpv_render_context_report_swap(renderContext)
        }
    }

    private static func getProcAddress(_ name: UnsafePointer<CChar>?) -> UnsafeMutableRawPointer? {
        guard let name else { return nil }
        let symbol = String(cString: name)
        let cfSymbol = symbol as CFString
        if let bundle = CFBundleGetBundleWithIdentifier("com.apple.opengles" as CFString),
           let address = CFBundleGetFunctionPointerForName(bundle, cfSymbol) {
            return address
        }
        if let address = dlsym(Self.openGLESHandle, symbol) {
            return address
        }
        return dlsym(dlopen(nil, RTLD_LAZY), symbol)
    }

    private func destroyRenderContext() {
        let cleanup = { [weak self] in
            guard let self, let renderContext = self.mpvRenderContext else { return }
            self.mpvRenderContext = nil
            self.renderPending = false
            EAGLContext.setCurrent(self.glContext)
            mpv_render_context_set_update_callback(renderContext, nil, nil)
            mpv_render_context_free(renderContext)
            EAGLContext.setCurrent(nil)
        }

        if Thread.isMainThread {
            cleanup()
        } else {
            DispatchQueue.main.sync(execute: cleanup)
        }
    }
#endif

    @objc private func recheckAirPlayOnBecomingActive() {
        guard suppressedMPVPlayIntent != nil, nativeAirPlay == nil, !nativeEnded else { return }
        if NativeAirPlaySession.hasAirPlayAudioRoute { tryAirPlayForCurrentRoute() }
        else { resumeMPVWhenLocal() }
    }

    private func setupNotifications() {
        NotificationCenter.default.addObserver(self, selector: #selector(enterBackground),
                                               name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(enterForeground),
                                               name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(airPlayRouteDidChange(_:)),
                                               name: AVAudioSession.routeChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(recheckAirPlayOnBecomingActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func enterBackground() {
        // A selected AirPlay receiver uses the existing background-audio capability.
        if nativeExternalActive { return }
        if nativeAirPlay != nil {
            if nativeOwnsPlayback { returnNativePlaybackToMPV() }
            else { clearNativeAirPlay() }
            airPlayAttempted = false
        }
        guard mpv != nil else { return }
#if targetEnvironment(simulator)
        stopRenderPump()
#endif
        if suppressedMPVPlayIntent != nil { pauseMPV(); return }
        pausePlayback()
        setStringProperty("vid", "no")
    }

    @objc private func enterForeground() {
        if airPlayOwnsTransport { return }
        if suppressedMPVPlayIntent != nil {
            if NativeAirPlaySession.hasAirPlayAudioRoute { tryAirPlayForCurrentRoute() }
            else { resumeMPVWhenLocal() }
            return
        }
        if let intent = suspendedNativePlayIntent {
            suspendedNativePlayIntent = nil
            if intent { playPlayback() }
            return
        }
        guard mpv != nil else { return }
        setStringProperty("vid", "auto")
#if targetEnvironment(simulator)
        startRenderPump()
#endif
        playPlayback()
    }

    // MARK: - Playback API

    func loadFile(
        _ urlString: String, audioUrl: String? = nil, requestHeaders: [String: String] = [:],
        subtitles: [PluginSubtitle] = [], airPlayContentKey: String = "", airPlayResumePositionMs: Int64 = 0,
        airPlayResumeFraction: Float = 0, airPlayIsLive: Bool = false
    ) {
        let request = PendingLoadRequest(
            urlString: urlString,
            audioUrl: audioUrl,
            requestHeaders: requestHeaders,
            subtitles: subtitles,
            airPlayContentKey: airPlayContentKey, airPlayResumePositionMs: airPlayResumePositionMs,
            airPlayResumeFraction: airPlayResumeFraction, airPlayIsLive: airPlayIsLive,
            queuedAtUptime: ProcessInfo.processInfo.systemUptime
        )

        if Thread.isMainThread {
            queueLoad(request)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.queueLoad(request)
            }
        }
    }

    private func queueLoad(_ request: PendingLoadRequest) {
        clearNativeAirPlay()
        if alternativesSource != request.urlString || alternativesContentKey != request.airPlayContentKey {
            airPlayAlternatives.removeAll()
        }
        airPlaySource = nil
        airPlayAttempted = false
        suppressedMPVPlayIntent = nil
        pendingRestore = nil
        airPlayStatusTimeout?.cancel()
        airPlayStatusLabel?.removeFromSuperview()
        mpvParkedTracks = nil
        mpvIsParkedForAirPlay = false
        airPlayAttemptQueue.removeAll()
        triedAirPlayURLs.removeAll()
        pendingLoadRequest = request
        attemptStartPendingLoad()
    }

    private func attemptStartPendingLoad() {
        guard let request = pendingLoadRequest else { return }
        guard mpv != nil else { return }
        layoutMetalLayer()
        guard isViewportReadyForPlayback(queuedAtUptime: request.queuedAtUptime) else {
            schedulePendingLoadRetry()
            return
        }

        pendingLoadRequest = nil
        pendingLoadRetryWorkItem?.cancel()
        pendingLoadRetryWorkItem = nil
        startLoad(request)
    }

    private func startLoad(_ request: PendingLoadRequest) {
        guard mpv != nil else { return }
#if targetEnvironment(simulator)
        startRenderPump()
        scheduleRender(force: true)
#else
        layoutMetalLayer()
#endif
        clearPlaybackError()
        mpvLoadGeneration = UUID()
        mpvIsParkedForAirPlay = false
        let generation = mpvLoadGeneration
        let sanitizedHeaders = sanitizeRequestHeaders(request.requestHeaders)
        activeRequestHeaders = sanitizedHeaders
        applyRequestHeaders(sanitizedHeaders)
        hasLoadedCurrentFile = false
        isPlayerLoading = true
        isPlayerPlaying = false
        isPlayerEnded = false
        durationMs = 0
        positionMs = 0
        bufferedMs = 0
        if !embeddedPreviewMode {
            if let detached = Self.detachedAirPlayOwner, detached !== self { detached.destroyPlayer() }
            Self.currentAirPlayOwner = self
            activeLoadURL = request.urlString
            activeLoadRequest = request
            nativeOriginalDuration = nil
            initialAirPlayResumePending = pendingRestore == nil
                && NativeAirPlaySession.hasAirPlayAudioRoute && !request.airPlayIsLive
                && (request.airPlayResumePositionMs > 0 || request.airPlayResumeFraction > 0)
            airPlaySource = AirPlaySource.directURL(
                request.urlString, audioURL: request.audioUrl, headers: request.requestHeaders
            )
            if NativeAirPlaySession.hasAirPlayAudioRoute { silenceLocalForAirPlay() }
        }
        command("loadfile", args: [request.urlString, "replace"])
        if suppressedMPVPlayIntent != nil { pauseMPV() }
        // Restore plugin tracks before applying the previous selections, on FILE_LOADED.
        if pendingRestore != nil && mpvParkedTracks != nil { return }
        if let audioUrl = request.audioUrl, !audioUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                guard let self, self.mpvLoadGeneration == generation else { return }
                self.command("audio-add", args: [audioUrl, "select"], checkForErrors: false)
            }
        }

        for subtitle in request.subtitles {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self, self.mpvLoadGeneration == generation else { return }
                self.addSubtitle(subtitle, mode: "auto")
            }
        }
    }

    private func isViewportReadyForPlayback(queuedAtUptime: TimeInterval) -> Bool {
        guard isViewLoaded, view.window != nil else { return false }
        let bounds = view.bounds
        guard bounds.width > 1, bounds.height > 1 else { return false }
        if bounds.width >= bounds.height { return true }

        let age = ProcessInfo.processInfo.systemUptime - queuedAtUptime
        return age >= 0.9
    }

    private func schedulePendingLoadRetry() {
        guard pendingLoadRetryWorkItem == nil else { return }

        let workItem = DispatchWorkItem { [weak self] in
            self?.pendingLoadRetryWorkItem = nil
            self?.attemptStartPendingLoad()
        }
        pendingLoadRetryWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: workItem)
    }

    func playPlayback() {
        if nativeOwnsPlayback, let session = nativeAirPlay {
            nativeWantsPlay = true
            if #available(iOS 16.0, *) { session.player.defaultRate = nativeRate }
            session.setPlaying(true)
            refreshPlaybackState()
            return
        }
        if pendingRestore?.isOpening == true {
            pendingRestore?.updatePlay(true)
            return
        }
        if nativeEnded {
            nativeEnded = false
            airPlayAttempted = false
            if mpvParkedTracks != nil {
                if NativeAirPlaySession.hasAirPlayAudioRoute {
                    suppressedMPVPlayIntent = true
                    tryAirPlayForCurrentRoute()
                } else {
                    suppressedMPVPlayIntent = true
                    resumeMPVWhenLocal()
                }
                return
            }
            seekToMs(0)
        }
        guard mpv != nil else { return }
        if !embeddedPreviewMode, NativeAirPlaySession.hasAirPlayAudioRoute {
            suppressedMPVPlayIntent = true
            pauseMPV()
            tryAirPlayForCurrentRoute()
            return
        }
#if targetEnvironment(simulator)
        startRenderPump()
#endif
        publishNowPlayingForPlaybackSession()
        setFlag("pause", false)
        isPlayerPlaying = true
        syncNowPlayingPlaybackState(isPlaying: true)
#if targetEnvironment(simulator)
        scheduleRender(force: true)
#endif
    }

    func pausePlayback() {
        if nativeOwnsPlayback, let session = nativeAirPlay {
            nativeWantsPlay = false
            session.setPlaying(false)
            refreshPlaybackState()
            return
        }
        if pendingRestore?.isOpening == true {
            pendingRestore?.updatePlay(false)
            return
        }
        if suppressedMPVPlayIntent != nil { suppressedMPVPlayIntent = false }
        pauseMPV()
    }

    private func pauseMPV() {
        guard mpv != nil else { return }
        setFlag("pause", true)
        isPlayerPlaying = false
        syncNowPlayingPlaybackState(isPlaying: false)
#if targetEnvironment(simulator)
        scheduleRender(force: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, self.mpv != nil, self.getFlag("pause") else { return }
            self.stopRenderPump()
        }
#endif
    }

    func seekToMs(_ ms: Int64) {
        if nativeOwnsPlayback {
            seekNative(to: Double(ms) / 1000)
            return
        }
        if pendingRestore?.isOpening == true || (nativeEnded && mpvIsParkedForAirPlay) {
            pendingRestore?.updatePosition(ms)
            return
        }
        if nativeEnded { nativeEnded = false }
        guard mpv != nil else { return }
        let seconds = Double(ms) / 1000.0
        command("seek", args: [String(format: "%.3f", seconds), "absolute"])
    }

    func seekByMs(_ ms: Int64, exact: Bool = false) {
        if pendingRestore?.isOpening == true {
            let (position, overflow) = (pendingRestore?.positionMs ?? 0).addingReportingOverflow(ms)
            if !overflow { pendingRestore?.updatePosition(position) }
            return
        }
        if nativeOwnsPlayback {
            guard let seconds = nativeAirPlay?.player.currentTime().seconds, seconds.isFinite else { return }
            seekNative(to: seconds + Double(ms) / 1000)
            return
        }
        guard mpv != nil else { return }
        let seconds = Double(ms) / 1000.0
        let seekMode = exact ? "relative+exact" : "relative"
        command("seek", args: [String(format: "%.3f", seconds), seekMode])
    }

    func retryPlayback() {
        if nativeOwnsPlayback { returnNativePlaybackToMPV() }
        nativeEnded = false
        guard mpv != nil else { return }
        if let path = getString("path") {
            clearPlaybackError()
            applyRequestHeaders(activeRequestHeaders)
            let pos = getDouble("time-pos")
            command("loadfile", args: [path, "replace"])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.command("seek", args: [String(format: "%.3f", pos), "absolute"])
            }
        }
    }

    func configureVideoOutput(
        hardwareDecoder: String,
        targetColorspaceHint: Bool,
        toneMapping: String,
        hdrComputePeak: Bool,
        targetPrimaries: String,
        targetTransfer: String,
        extendedDynamicRange: Bool,
        deband: Bool,
        interpolation: Bool,
        brightness: Int,
        contrast: Int,
        saturation: Int,
        gamma: Int
    ) {
#if !targetEnvironment(simulator)
        metalLayer.wantsExtendedDynamicRangeContent = extendedDynamicRange
#endif
        guard mpv != nil else { return }

#if targetEnvironment(simulator)
        setStringProperty("hwdec", "no")
#else
        setStringProperty("hwdec", hardwareDecoder)
#endif
        setStringProperty("target-colorspace-hint", targetColorspaceHint ? "yes" : "no")
        setStringProperty("tone-mapping", toneMapping)
        setStringProperty("hdr-compute-peak", hdrComputePeak ? "yes" : "no")
        setStringProperty("target-prim", targetPrimaries)
        setStringProperty("target-trc", targetTransfer)
        setStringProperty("deband", deband ? "yes" : "no")
        setStringProperty("interpolation", interpolation ? "yes" : "no")
        setVideoEqualizer("brightness", brightness)
        setVideoEqualizer("contrast", contrast)
        setVideoEqualizer("saturation", saturation)
        setVideoEqualizer("gamma", gamma)
    }

    func configureAudioOutput(audioOutput: String) {
        guard mpv != nil else { return }
        let resolvedAudioOutput: String
        if audioOutput.contains("avfoundation") {
            resolvedAudioOutput = Self.defaultAudioOutput
        } else {
            resolvedAudioOutput = audioOutput
        }
        setStringProperty("ao", resolvedAudioOutput)
    }

    /// Spills mpv's demuxer cache to disk so a backgrounded player does not refetch what it
    /// already had. Kotlin owns the directory and empties it on player exit, app start and app
    /// background — mpv has no size ceiling of its own for `cache-on-disk`.
    ///
    /// mpv reads these when it opens a stream, so this has to land before the next load.
    func configureStreamCache(directory: String?) {
        guard mpv != nil else { return }
        guard let directory, !directory.isEmpty else {
            setStringProperty("cache-on-disk", "no")
            return
        }
        setStringProperty("cache", "yes")
        setStringProperty("cache-dir", directory)
        setStringProperty("cache-on-disk", "yes")
        // Without a back-buffer mpv discards data behind the playhead, so seeking backwards
        // into the band the seek bar draws would go back to the network — which is exactly the
        // thing the cache is meant to prevent. Sized to match the forward read-ahead.
        setStringProperty("demuxer-max-bytes", "\(Self.streamCacheBytes)")
        setStringProperty("demuxer-max-back-bytes", "\(Self.streamCacheBytes)")
    }

    /// Read-ahead and back-buffer each get this much. The on-disk cache spills past it, so this
    /// bounds memory rather than how much of the file may be cached.
    private static let streamCacheBytes = 64 * 1024 * 1024

    func setSpeed(_ speed: Float) {
        if speed.isFinite && speed > 0 {
            nativeRate = speed
            if nativeOwnsPlayback, let player = nativeAirPlay?.player {
                if #available(iOS 16.0, *) { player.defaultRate = speed }
                if player.rate != 0 { player.rate = speed }
            }
        }
        guard mpv != nil else { return }
        var s = Double(speed)
        mpv_set_property(mpv, "speed", MPV_FORMAT_DOUBLE, &s)
    }

    func setMuted(_ muted: Bool) {
        if nativeOwnsPlayback { nativeAirPlay?.player.isMuted = muted }
        guard mpv != nil else { return }
        setFlag("mute", muted)
    }

    func setVolumeBoost(_ multiplier: Float) {
        guard mpv != nil else { return }
        let boost = max(1.0, min(2.0, Double(multiplier)))
        var volume = 100.0
        mpv_set_property(mpv, "volume", MPV_FORMAT_DOUBLE, &volume)
        if boost <= 1.001 {
            checkError(mpv_set_property_string(mpv, "af", ""))
        } else {
            checkError(mpv_set_property_string(mpv, "af", "lavfi=[volume=\(String(format: "%.2f", boost))]"))
        }
    }

    func setEmbeddedPreviewMode(_ enabled: Bool) {
        guard embeddedPreviewMode != enabled else { return }
        embeddedPreviewMode = enabled
        if enabled {
            clearNativeAirPlay()
            if Self.currentAirPlayOwner === self { Self.currentAirPlayOwner = nil }
        }
        refreshImmersiveSystemUI()
    }

    func setResize(_ mode: Int) {
        guard mpv != nil else { return }
        switch mode {
        case 1: // Fill
            setStringProperty("panscan", "1.0")
            setStringProperty("video-unscaled", "no")
        case 2: // Zoom
            setStringProperty("panscan", "1.0")
            setStringProperty("video-unscaled", "no")
        default: // Fit
            setStringProperty("panscan", "0.0")
            setStringProperty("video-unscaled", "no")
        }
    }

    // MARK: - Track selection

    func selectAudio(_ trackId: Int) {
        if nativeOwnsPlayback { nativeAirPlay?.selectTrack(trackId, for: .audible); return }
        guard mpv != nil else { return }
        var id = Int64(trackId)
        mpv_set_property(mpv, "aid", MPV_FORMAT_INT64, &id)
    }

    func selectSubtitle(_ trackId: Int) {
        if nativeOwnsPlayback { nativeAirPlay?.selectTrack(trackId < 0 ? nil : trackId, for: .legible); return }
        guard mpv != nil else { return }
        if trackId < 0 {
            setStringProperty("sid", "no")
        } else {
            var id = Int64(trackId)
            mpv_set_property(mpv, "sid", MPV_FORMAT_INT64, &id)
        }
    }

    func addSubtitleUrl(_ url: String) {
        if nativeOwnsPlayback {
            showAirPlayStatus("AirPlay uses subtitles included in the stream.")
            return
        }
        guard mpv != nil else { return }
        command("sub-add", args: [url, "select"])
    }

    private func addSubtitle(_ subtitle: PluginSubtitle, mode: String) {
        guard mpv != nil else { return }
        let subtitleHeaders = sanitizeRequestHeaders(subtitle.headers ?? [:])
        let previousHeaders = activeRequestHeaders

        if !subtitleHeaders.isEmpty {
            applyRequestHeaders(previousHeaders.merging(subtitleHeaders) { _, subtitleValue in subtitleValue })
        }

        command(
            "sub-add",
            args: [subtitle.url, mode, subtitle.name ?? subtitle.language, subtitle.language],
            checkForErrors: false
        )

        if !subtitleHeaders.isEmpty {
            applyRequestHeaders(previousHeaders)
        }
    }

    func removeExternalSubtitles() {
        if nativeOwnsPlayback { return }
        guard mpv != nil else { return }
        let count = getInt("track-list/count")
        for i in stride(from: count - 1, through: 0, by: -1) {
            let type = getString("track-list/\(i)/type") ?? ""
            let external = getFlag("track-list/\(i)/external")
            if type == "sub" && external {
                let id = getInt("track-list/\(i)/id")
                command("sub-remove", args: ["\(id)"], checkForErrors: false)
            }
        }
        setStringProperty("sid", "no")
    }

    func removeExternalSubtitlesAndSelect(_ trackId: Int) {
        if nativeOwnsPlayback { selectSubtitle(trackId); return }
        guard mpv != nil else { return }
        let count = getInt("track-list/count")
        for i in stride(from: count - 1, through: 0, by: -1) {
            let type = getString("track-list/\(i)/type") ?? ""
            let external = getFlag("track-list/\(i)/external")
            if type == "sub" && external {
                let id = getInt("track-list/\(i)/id")
                command("sub-remove", args: ["\(id)"], checkForErrors: false)
            }
        }
        if trackId >= 0 {
            selectSubtitle(trackId)
        } else {
            setStringProperty("sid", "no")
        }
    }

    func setSubtitleDelayMs(_ delayMs: Int) {
        guard mpv != nil else { return }
        var delaySeconds = Double(max(-600_000, min(600_000, delayMs))) / 1000.0
        checkError(mpv_set_property(mpv, "sub-delay", MPV_FORMAT_DOUBLE, &delaySeconds))
    }

    func applySubtitleStyle(
        textColor: String,
        backgroundColor: String,
        outlineColor: String,
        outlineSize: Float,
        shadowOffset: Float,
        bold: Bool,
        fontSize: Float,
        fontFamily: String,
        fontDirectory: String?,
        subPos: Int
    ) {
        guard mpv != nil else { return }

        checkError(mpv_set_property_string(mpv, "sub-ass-override", "no"))
        checkError(mpv_set_property_string(mpv, "sub-color", textColor))
        checkError(mpv_set_property_string(mpv, "sub-back-color", backgroundColor))
        checkError(mpv_set_property_string(mpv, "sub-outline-color", outlineColor))
        // The shadow reuses the outline colour: Kotlin only offers one edge colour, and a
        // shadow in a second unrelated colour is not something a user asked for.
        checkError(mpv_set_property_string(mpv, "sub-shadow-color", outlineColor))
        // opaque-box replaces the edge entirely, so it is only right when there is no edge to
        // draw and the background is actually opaque.
        let hasEdge = outlineSize > 0 || shadowOffset > 0
        let borderStyle = (!hasEdge && !backgroundColor.hasPrefix("#00")) ? "opaque-box" : "outline-and-shadow"
        checkError(mpv_set_property_string(mpv, "sub-border-style", borderStyle))
        setStringProperty("sub-bold", bold ? "yes" : "no")
        if let fontDirectory, !fontDirectory.isEmpty {
            checkError(mpv_set_property_string(mpv, "sub-fonts-dir", fontDirectory))
        }
        checkError(mpv_set_property_string(mpv, "sub-font", fontFamily))

        var outline = Double(outlineSize)
        checkError(mpv_set_property(mpv, "sub-outline-size", MPV_FORMAT_DOUBLE, &outline))

        var shadow = Double(shadowOffset)
        checkError(mpv_set_property(mpv, "sub-shadow-offset", MPV_FORMAT_DOUBLE, &shadow))

        var size = Double(fontSize)
        checkError(mpv_set_property(mpv, "sub-font-size", MPV_FORMAT_DOUBLE, &size))

        var position = Int64(subPos)
        checkError(mpv_set_property(mpv, "sub-pos", MPV_FORMAT_INT64, &position))
    }

    fileprivate func destroyOrDetachAirPlay() {
        guard nativeExternalActive, activeLoadRequest?.airPlayIsLive != true, let player = nativeAirPlay?.player, player.isExternalPlaybackActive else {
            destroyPlayer()
            return
        }
        if let old = Self.detachedAirPlayOwner, old !== self { old.destroyPlayer() }
        isDetachedFromPlayerUI = true
        Self.detachedAirPlayOwner = self
        airPlayStatusTimeout?.cancel()
        airPlayStatusLabel?.removeFromSuperview()
        releaseMPVBackend()
        detachedTimeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main
        ) { [weak self] _ in
            self?.refreshNativePlaybackState()
        }
    }

    func destroyPlayer() {
        let audioOwner = Self.detachedAirPlayOwner ?? Self.currentAirPlayOwner
        let ownsAudio = audioOwner == nil || audioOwner === self
        if Self.detachedAirPlayOwner === self { Self.detachedAirPlayOwner = nil }
        if Self.currentAirPlayOwner === self { Self.currentAirPlayOwner = nil }
        clearNativeAirPlay()
        airPlaySource = nil
        airPlayStatusTimeout?.cancel()
        airPlayStatusLabel?.removeFromSuperview()
        NotificationCenter.default.removeObserver(self)
        if ownsAudio { UIApplication.shared.endReceivingRemoteControlEvents() }
        resignFirstResponder()
        nowPlayingInstance?.invalidate()
        nowPlayingInstance = nil
        if ownsAudio { deactivateAudioSession() }
        clearPlaybackError()
        releaseMPVBackend()
    }

    private func releaseMPVBackend() {
        mpvLoadGeneration = UUID()
#if targetEnvironment(simulator)
        stopRenderPump()
#endif
        pendingLoadRetryWorkItem?.cancel()
        pendingLoadRetryWorkItem = nil
        pendingSurfaceLayoutWorkItems.forEach { $0.cancel() }
        pendingSurfaceLayoutWorkItems.removeAll(keepingCapacity: false)
        pendingLoadRequest = nil
        guard let ctx = mpv else { return }
#if targetEnvironment(simulator)
        destroyRenderContext()
#endif
        mpv = nil
        mpv_set_wakeup_callback(ctx, nil, nil)
        // Let any queued event callbacks release the libmpv handle before destroying it.
        eventQueue.sync { mpv_terminate_destroy(ctx) }
    }

    private func activateAudioSessionForPlayback() {
        // MPV state updates must not reset the route-sharing policy during a handoff.
        guard nativeAirPlay == nil, !airPlayPickerPresenting else { return }
        if let detached = Self.detachedAirPlayOwner, detached !== self { return }
        if embeddedPreviewMode, let owner = Self.currentAirPlayOwner, owner !== self { return }
        do {
            let session = AVAudioSession.sharedInstance()
            if !embeddedPreviewMode {
                try NativeAirPlaySession.configureVideoAudioSession()
            } else {
                try session.setCategory(.playback, mode: .moviePlayback)
                try session.setActive(true)
            }
        } catch {
            print("[NowPlaying] Failed to activate audio session: \(error)")
        }
    }

    private func deactivateAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("[NowPlaying] Failed to deactivate audio session: \(error)")
        }
    }

    fileprivate func prepareAirPlayPicker() {
        airPlayPickerPresenting = true
        guard nativeAirPlay == nil else { return }
        // The session policy must be set before the system presents its routes.
        // Merely opening/cancelling the picker never touches the playback transport.
        try? NativeAirPlaySession.configureVideoAudioSession()
    }

    fileprivate func finishAirPlayPicker() {
        airPlayPickerPresenting = false
        if nativeAirPlay == nil { airPlayAttempted = false }
        tryAirPlayForCurrentRoute()
    }

    @objc private func airPlayRouteDidChange(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self, Self.currentAirPlayOwner === self else { return }
            if NativeAirPlaySession.hasAirPlayAudioRoute {
                if self.nativeExternalActive {
                    self.showExternalReceiver()
                } else {
                    self.silenceLocalForAirPlay()
                    self.tryAirPlayForCurrentRoute()
                }
            } else if self.nativeAirPlay == nil {
                self.airPlayAttempted = false
                self.resumeMPVWhenLocal()
            }
        }
    }

    fileprivate func setAirPlayAlternativeUrls(sourceUrl: String, contentKey: String, urls: [String]) {
        alternativesSource = sourceUrl
        alternativesContentKey = contentKey
        airPlayAlternatives = AirPlaySource.orderedAlternatives(urls, excluding: sourceUrl)
        if sourceUrl == activeLoadURL, contentKey == activeLoadRequest?.airPlayContentKey, airPlayAttempted, !nativeExternalActive, !nativeEnded,
           isViewLoaded, view.window != nil, NativeAirPlaySession.hasAirPlayAudioRoute {
            airPlayAttemptQueue = airPlayAlternatives.filter { !triedAirPlayURLs.contains($0) }
            if nativeAirPlay == nil { _ = startNextAirPlayCandidate() }
        }
    }

    private func silenceLocalForAirPlay() {
        guard !embeddedPreviewMode, !nativeOwnsPlayback, mpv != nil,
              NativeAirPlaySession.hasAirPlayAudioRoute else { return }
        if suppressedMPVPlayIntent == nil { suppressedMPVPlayIntent = !getFlag("pause") }
        if !getFlag("pause") { pauseMPV() }
    }

    private func tryAirPlayForCurrentRoute() {
        guard !embeddedPreviewMode, Self.currentAirPlayOwner === self,
              isViewLoaded, view.window != nil,
              UIApplication.shared.applicationState != .background,
              NativeAirPlaySession.hasAirPlayAudioRoute,
              !airPlayAttempted, nativeAirPlay == nil, !nativeEnded,
              mpvIsParkedForAirPlay || hasLoadedCurrentFile || !currentErrorMessage.isEmpty,
              mpvIsParkedForAirPlay || !getFlag("eof-reached") || !currentErrorMessage.isEmpty else { return }
        silenceLocalForAirPlay()
        airPlayAttempted = true
        triedAirPlayURLs.removeAll()
        let alternatives = activeLoadRequest?.airPlayIsLive == false
            && alternativesSource == activeLoadURL && alternativesContentKey == activeLoadRequest?.airPlayContentKey
            ? airPlayAlternatives : []
        airPlayAttemptQueue = (airPlaySource.map { [$0] } ?? []) + alternatives
        if !mpvIsParkedForAirPlay { nativeOriginalDuration = getDouble("duration") }
        if !startNextAirPlayCandidate() { showAirPlayUnavailable() }
    }

    @discardableResult
    private func startNextAirPlayCandidate() -> Bool {
        guard NativeAirPlaySession.hasAirPlayAudioRoute,
              UIApplication.shared.applicationState != .background,
              !airPlayAttemptQueue.isEmpty else { return false }
        let url = airPlayAttemptQueue.removeFirst()
        guard triedAirPlayURLs.insert(url).inserted else { return startNextAirPlayCandidate() }
        let alternate = url != airPlaySource
        activeAttemptIsAlternate = alternate
        let session = NativeAirPlaySession()
        nativeAirPlay = session
        session.onEvent = { [weak self, weak session] event in
            guard let self, let session, self.nativeAirPlay === session else { return }
            self.handleAirPlayEvent(event)
        }
        session.start(url: url, alternate: alternate) { [weak self, weak session] targetDuration in
            guard let self, let session, self.nativeAirPlay === session,
                  Self.currentAirPlayOwner === self, let mpv = self.mpv,
                  !self.embeddedPreviewMode,
                  self.mpvIsParkedForAirPlay || !self.getFlag("eof-reached") || !self.currentErrorMessage.isEmpty,
                  UIApplication.shared.applicationState != .background else { return nil }

            let wasParked = self.mpvIsParkedForAirPlay
            if !wasParked { self.refreshPlaybackState() }
            let localPosition = wasParked ? Double(self.pendingRestore?.positionMs ?? 0) / 1000 : self.getDouble("time-pos")
            let duration = wasParked ? (self.nativeOriginalDuration ?? .nan) : self.getDouble("duration")
            let isLive = self.activeLoadRequest?.airPlayIsLive == true
            let resumeHint = self.initialAirPlayResumePending ? self.activeLoadRequest : nil
            let position = AirPlaySource.handoffPosition(
                localPosition: localPosition, resumeMs: resumeHint?.airPlayResumePositionMs ?? 0,
                resumeFraction: resumeHint?.airPlayResumeFraction ?? 0, duration: duration, candidateDuration: targetDuration
            )
            if alternate, !AirPlaySource.canUseAlternate(position: position, originalDuration: duration, alternateDuration: targetDuration) {
                return nil
            }
            let shouldPlay = self.suppressedMPVPlayIntent ?? !self.getFlag("pause")
            // Confirm MPV is paused before the second engine may emit sound.
            var pauseFlag: Int32 = 1
            guard mpv_set_property(mpv, "pause", MPV_FORMAT_FLAG, &pauseFlag) >= 0 else { return nil }

            self.nativeOwnsPlayback = true
            self.nativeWantsPlay = shouldPlay
            self.nativeEnded = false
            session.player.isMuted = self.getFlag("mute")
            if #available(iOS 16.0, *) { session.player.defaultRate = self.nativeRate }
            self.isPlayerLoading = true
            self.isPlayerPlaying = false
            return (!isLive && position.isFinite ? max(0, position) : nil, shouldPlay)
        }
        return true
    }

    private func showExternalReceiver() {
        let receiver = AVAudioSession.sharedInstance().currentRoute.outputs.first { $0.portType == .airPlay }?.portName
        showAirPlayStatus(receiver.map { "AirPlay · " + $0 } ?? "AirPlay video", persistent: true)
    }

    private func showAirPlayUnavailable() {
        if NativeAirPlaySession.hasAirPlayAudioRoute {
            showAirPlayStatus("AirPlay video unavailable. Choose iPhone in AirPlay to resume here.", persistent: true)
        }
    }

    private func handleAirPlayEvent(_ event: NativeAirPlaySession.Event) {
        switch event {
        case .activated:
            nativeExternalActive = true
            initialAirPlayResumePending = false
            pendingRestore = nil
            airPlayAttemptQueue.removeAll()
            nativeAirPlay?.applyPreferredLanguages(
                audio: audioTracks.first(where: { $0.selected })?.lang,
                subtitle: subtitleTracks.first(where: { $0.selected })?.lang
            )
            parkMPV()
            refreshNativePlaybackState()
            showExternalReceiver()
        case .ended:
            if isDetachedFromPlayerUI { destroyPlayer(); return }
            refreshNativePlaybackState()
            clearNativeAirPlay()
            airPlayStatusLabel?.removeFromSuperview()
            nativeEnded = true
            pendingRestore = AirPlayLocalReturn(positionMs: 0, play: false)
            suppressedMPVPlayIntent = nil
            isPlayerPlaying = false
            isPlayerLoading = false
            isPlayerEnded = true
            syncNowPlayingPlaybackState(isPlaying: false)
        case .intentChanged(let shouldPlay):
            nativeWantsPlay = shouldPlay
            refreshNativePlaybackState()
        case .playbackStateChanged:
            refreshNativePlaybackState()
        case .disconnected:
            returnNativePlaybackToMPV()
            if !NativeAirPlaySession.hasAirPlayAudioRoute { airPlayAttempted = false }
        case .failed:
            if !nativeExternalActive && !isDetachedFromPlayerUI {
                let intent = nativeOwnsPlayback ? nativeWantsPlay : suppressedMPVPlayIntent
                clearNativeAirPlay()
                suppressedMPVPlayIntent = intent
                if startNextAirPlayCandidate() { return }
            }
            returnNativePlaybackToMPV()
            showAirPlayUnavailable()
        }
    }

    /// After AVPlayer confirms video on a receiver, stop the local demuxer and decoders.
    private func parkMPV() {
        guard mpv != nil, !mpvIsParkedForAirPlay else { return }
        if mpvParkedTracks == nil {
            mpvParkedTracks = (getString("aid") ?? "auto", getString("sid") ?? "auto")
        }
        mpvIsParkedForAirPlay = true
        mpvLoadGeneration = UUID()
#if targetEnvironment(simulator)
        stopRenderPump()
#endif
        command("stop", checkForErrors: false)
    }

    private func returnNativePlaybackToMPV() {
        if isDetachedFromPlayerUI { destroyPlayer(); return }
        let wantsPlay = nativeOwnsPlayback ? nativeWantsPlay : suppressedMPVPlayIntent
        let duration = nativeAirPlay?.player.currentItem?.duration.seconds ?? .nan
        let position = nativeAirPlay?.player.currentTime().seconds ?? .nan
        if mpvParkedTracks != nil {
            let timelinesMatch = !activeAttemptIsAlternate || AirPlaySource.sameTimeline(nativeOriginalDuration ?? .nan, duration)
            let restorePosition = (activeLoadRequest?.airPlayIsLive != true && duration.isFinite && duration > 0 && timelinesMatch)
                ? AirPlaySource.milliseconds(position) : nil
            pendingRestore = AirPlayLocalReturn(positionMs: restorePosition, play: wantsPlay ?? false)
        }
        // Stop the second engine before changing MPV's pause flag.
        clearNativeAirPlay()
        airPlayAttemptQueue.removeAll()
        suppressedMPVPlayIntent = wantsPlay
        if NativeAirPlaySession.hasAirPlayAudioRoute {
            pauseMPV()
            showAirPlayUnavailable()
        } else {
            resumeMPVWhenLocal()
        }
    }

    private func resumeMPVWhenLocal() {
        guard AirPlayLocalReturn.canReturn(
            airPlayAudioSelected: NativeAirPlaySession.hasAirPlayAudioRoute,
            isBackground: UIApplication.shared.applicationState == .background
        ) else { return }
        airPlayStatusLabel?.removeFromSuperview()
        guard let intent = suppressedMPVPlayIntent else { return }
        suppressedMPVPlayIntent = nil
        if pendingRestore != nil, let request = activeLoadRequest, mpvParkedTracks != nil {
            nativeEnded = false
            pendingRestore?.beginOpening(withLatestIntent: intent)
            setFlag("pause", true)
            startLoad(request)
        } else if intent {
            playPlayback()
        } else {
            pauseMPV()
        }
        refreshPlaybackState()
    }

    private func finishMPVRestoreIfNeeded() {
        guard let restore = pendingRestore, restore.isOpening, let trackOptions = mpvParkedTracks,
              pendingLoadRequest == nil else { return }
        pendingRestore = nil
        airPlayStatusTimeout?.cancel()
        airPlayStatusLabel?.removeFromSuperview()
        mpvParkedTracks = nil
        setStringProperty("aid", trackOptions.audio)
        setStringProperty("sid", trackOptions.subtitle)
        if let positionMs = restore.positionMs, positionMs > 0 { seekToMs(positionMs) }
        if restore.play { playPlayback() }
        else { pauseMPV() }
    }

    private func clearNativeAirPlay() {
        if let detachedTimeObserver, let player = nativeAirPlay?.player {
            player.removeTimeObserver(detachedTimeObserver)
        }
        detachedTimeObserver = nil
        nativeAirPlay?.onEvent = nil
        nativeAirPlay?.stop()
        nativeAirPlay = nil
        nativeOwnsPlayback = false
        nativeExternalActive = false
        nativeWantsPlay = false
        nativeEnded = false
    }

    private func seekNative(to seconds: Double) {
        guard nativeExternalActive, let player = nativeAirPlay?.player,
              let duration = player.currentItem?.duration.seconds,
              duration.isFinite, duration > 0, seconds.isFinite else { return }
        let target = CMTime(seconds: min(max(seconds, 0), duration), preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func refreshNativePlaybackState() {
        guard let player = nativeAirPlay?.player else { return }
        guard nativeExternalActive else {
            // Do not publish a transient zero while AVPlayer is preparing its initial seek.
            isPlayerLoading = true
            isPlayerPlaying = false
            return
        }
        let time = player.currentTime()
        let current = time.seconds
        let item = player.currentItem
        let nativeDuration = item?.duration.seconds ?? .nan
        durationMs = AirPlaySource.milliseconds(nativeDuration) ?? 0
        positionMs = AirPlaySource.milliseconds(current) ?? 0
        bufferedMs = item?.loadedTimeRanges.lazy.compactMap { value -> Int64? in
            let range = value.timeRangeValue
            return CMTimeRangeContainsTime(range, time: time)
                ? AirPlaySource.milliseconds(CMTimeRangeGetEnd(range).seconds)
                : nil
        }.max() ?? positionMs
        currentSpeed = nativeRate
        isPlayerEnded = false
        let playbackStatus = player.timeControlStatus
        isPlayerLoading = nativeWantsPlay && playbackStatus == .waitingToPlayAtSpecifiedRate
        isPlayerPlaying = nativeWantsPlay && playbackStatus != .paused
        syncNowPlayingPlaybackState(isPlaying: isPlayerPlaying)
    }

    fileprivate func playerTracks(_ characteristic: AVMediaCharacteristic) -> [TrackInfo] {
        if nativeEnded { return [] }
        guard nativeOwnsPlayback, let session = nativeAirPlay else {
            return characteristic == .audible ? audioTracks : subtitleTracks
        }
        return session.tracks(characteristic).enumerated().map { index, track in
            TrackInfo(index: index, id: track.id, type: characteristic == .audible ? "audio" : "sub",
                      title: track.name, lang: track.language ?? "", selected: track.selected)
        }
    }

    private func showAirPlayStatus(_ message: String, persistent: Bool = false) {
        guard isViewLoaded, view.window != nil else { return }
        airPlayStatusTimeout?.cancel()
        airPlayStatusLabel?.removeFromSuperview()
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = message
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .callout)
        label.backgroundColor = UIColor.black.withAlphaComponent(0.82)
        label.textColor = .white
        label.isUserInteractionEnabled = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 66),
            label.widthAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.widthAnchor, multiplier: 0.85),
        ])
        airPlayStatusLabel = label
        UIAccessibility.post(notification: .announcement, argument: message)
        if persistent { return }
        let work = DispatchWorkItem { [weak self, weak label] in
            label?.removeFromSuperview()
            self?.airPlayStatusLabel = nil
        }
        airPlayStatusTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }

    // MARK: - State Update

    /// Lightweight state refresh — called by Kotlin polling (every 250ms).
    /// Only reads cheap scalar properties; does NOT re-enumerate tracks.
    func refreshPlaybackState() {
        if nativeOwnsPlayback { refreshNativePlaybackState(); return }
        if nativeEnded { return }
        guard mpv != nil else { return }
        let duration = getDouble("duration")
        let position = getDouble("time-pos")
        // demuxer-cache-time is the ABSOLUTE timestamp of the last buffered data, not a
        // duration ahead of the playhead. Adding position to it double-counts, which drove the
        // seek bar's buffered band to full within seconds of opening a file.
        let cachedUntil = getDouble("demuxer-cache-time")
        let speed = getDouble("speed")
        let paused = getFlag("pause")
        let eofReached = getFlag("eof-reached")
        let seeking = getFlag("seeking")
        let bufferingCache = getFlag("paused-for-cache")
        let hasPlaybackError = !currentErrorMessage.isEmpty
        let hasUsableMedia = hasLoadedCurrentFile ||
            duration > 0 ||
            position > 0 ||
            currentVideoWidth > 0 ||
            currentVideoHeight > 0

        if hasPlaybackError || eofReached {
            isPlayerLoading = false
        } else if seeking || bufferingCache {
            isPlayerLoading = true
        } else {
            isPlayerLoading = !hasUsableMedia
        }
        isPlayerPlaying = !paused && hasUsableMedia && !eofReached
        isPlayerEnded = eofReached
        durationMs = Int64(duration * 1000)
        positionMs = Int64(max(position, 0) * 1000)
        bufferedMs = Int64(max(cachedUntil, max(position, 0)) * 1000)
        currentSpeed = Float(speed > 0 ? speed : 1.0)

        let shouldPublishNowPlayingState = !isPlayerLoading || isPlayerPlaying || durationMs > 0 || positionMs > 0
        if shouldPublishNowPlayingState {
            syncNowPlayingPlaybackState(isPlaying: isPlayerPlaying)
        }
    }

    private func syncNowPlayingPlaybackState(isPlaying: Bool) {
        if let detached = Self.detachedAirPlayOwner, detached !== self { return }
        nowPlayingController.syncPlayback(
            positionMs: positionMs,
            durationMs: durationMs,
            isPlaying: isPlaying,
            playbackSpeed: currentSpeed
        )
    }

    /// Full state + track refresh — called from MPV event loop on property changes.
    func updateState() {
        refreshPlaybackState()
        if !airPlayOwnsTransport { refreshTracks() }
    }

    private func refreshTracks() {
        guard mpv != nil else { return }
        var audio = [TrackInfo]()
        var subs = [TrackInfo]()
        let count = getInt("track-list/count")
        var audioIdx = 0
        var subIdx = 0

        for i in 0..<count {
            let type = getString("track-list/\(i)/type") ?? ""
            let id = getInt("track-list/\(i)/id")
            let title = getTrackString(i, "title")
            let lang = getTrackString(i, "lang")
            let codec = getTrackString(i, "codec")
            let decoderDescription = getTrackString(i, "decoder-desc")
            let channels = getTrackString(i, "demux-channels")
            let channelCount = getInt("track-list/\(i)/demux-channel-count")
            let selected = getFlag("track-list/\(i)/selected")
            let displayTitle = formatTrackTitle(
                type: type,
                index: type == "audio" ? audioIdx : subIdx,
                title: title,
                lang: lang,
                codec: codec,
                decoderDescription: decoderDescription,
                channels: channels,
                channelCount: channelCount
            )

            if type == "audio" {
                audio.append(TrackInfo(index: audioIdx, id: id, type: type, title: displayTitle, lang: lang, selected: selected))
                audioIdx += 1
            } else if type == "sub" {
                subs.append(TrackInfo(index: subIdx, id: id, type: type, title: displayTitle, lang: lang, selected: selected))
                subIdx += 1
            }
        }
        audioTracks = audio
        subtitleTracks = subs
    }

    func updateNowPlayingMetadata(
        title: String,
        subtitle: String?,
        artworkUrl: String?
    ) {
        if let detached = Self.detachedAirPlayOwner, detached !== self { return }
        cachedNowPlayingMetadata = CachedNowPlayingMetadata(
            title: title,
            subtitle: subtitle,
            artworkUrl: artworkUrl
        )
        nowPlayingController.updateMetadata(
            title: title,
            subtitle: subtitle,
            artworkUrl: artworkUrl
        )
        publishNowPlayingForPlaybackSession()
    }

    func clearNowPlayingInfo() {
        guard !nativeExternalActive else { return }
        if let detached = Self.detachedAirPlayOwner, detached !== self { return }
        cachedNowPlayingMetadata = nil
        nowPlayingController.clear()
    }

    private func publishCachedNowPlayingInfoIfNeeded() {
        guard let metadata = cachedNowPlayingMetadata else { return }
        nowPlayingController.updateMetadata(
            title: metadata.title,
            subtitle: metadata.subtitle,
            artworkUrl: metadata.artworkUrl
        )
    }

    private func publishNowPlayingForPlaybackSession() {
        if let detached = Self.detachedAirPlayOwner, detached !== self { return }
        activateAudioSessionForPlayback()
        if isViewLoaded, view.window != nil {
            becomeFirstResponder()
        }
        UIApplication.shared.beginReceivingRemoteControlEvents()
        publishCachedNowPlayingInfoIfNeeded()
        syncNowPlayingPlaybackState(isPlaying: isPlayerPlaying)
    }

    private func getTrackString(_ index: Int, _ field: String) -> String {
        (getString("track-list/\(index)/\(field)") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func formatTrackTitle(
        type: String,
        index: Int,
        title: String,
        lang: String,
        codec: String,
        decoderDescription: String,
        channels: String,
        channelCount: Int
    ) -> String {
        let base = ifNotBlank(title)
            ?? localizedLanguageName(lang)
            ?? (type == "sub" ? "Subtitle \(index + 1)" : "Track \(index + 1)")
        let codecName = codecDisplayName(codec) ?? codecDisplayName(decoderDescription)
        let channelName = type == "audio" ? channelLayoutName(channels: channels, channelCount: channelCount) : nil
        let details = [channelName, codecName]
            .compactMap { $0 }
            .filter { detail in !base.localizedCaseInsensitiveContains(detail) }
        return details.isEmpty ? base : "\(base) (\(details.joined(separator: ", ")))"
    }

    private func ifNotBlank(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func localizedLanguageName(_ languageCode: String) -> String? {
        guard let code = ifNotBlank(languageCode) else { return nil }
        return Locale.current.localizedString(forLanguageCode: code) ?? code
    }

    private func channelLayoutName(channels: String, channelCount: Int) -> String? {
        if let normalized = ifNotBlank(channels), normalized != "unknown" {
            let lower = normalized.lowercased()
            if lower == "mono" { return "Mono" }
            if lower == "stereo" { return "Stereo" }
            return normalized
        }
        switch channelCount {
        case 1:
            return "Mono"
        case 2:
            return "Stereo"
        case 6:
            return "5.1"
        case 8:
            return "7.1"
        case let count where count > 0:
            return "\(count)ch"
        default:
            return nil
        }
    }

    private func codecDisplayName(_ value: String) -> String? {
        guard let raw = ifNotBlank(value) else { return nil }
        let codec = raw.lowercased()
        if codec.contains("eac3") || codec.contains("e-ac-3") || codec.contains("e ac-3") {
            return codec.contains("joc") || codec.contains("atmos") ? "E-AC-3-JOC" : "E-AC-3"
        }
        if codec.contains("truehd") || codec.contains("true hd") { return "TrueHD" }
        if codec.contains("ac3") || codec.contains("ac-3") { return "AC-3" }
        if codec.contains("dts-hd") || codec.contains("dtshd") || codec.contains("dts hd") { return "DTS-HD" }
        if codec.contains("dts") || codec == "dca" { return "DTS" }
        if codec.contains("aac") { return "AAC" }
        if codec.contains("mp3") || codec.contains("mpeg audio") { return "MP3" }
        if codec.contains("mp2") { return "MP2" }
        if codec.contains("opus") { return "Opus" }
        if codec.contains("vorbis") { return "Vorbis" }
        if codec.contains("flac") { return "FLAC" }
        if codec.contains("alac") { return "ALAC" }
        if codec.contains("pcm") || codec.contains("wav") { return "WAV" }
        if codec.contains("amr_wb") || codec.contains("amr-wb") { return "AMR-WB" }
        if codec.contains("amr_nb") || codec.contains("amr-nb") { return "AMR-NB" }
        if codec.contains("amr") { return "AMR" }
        if codec.contains("iamf") { return "IAMF" }
        if codec.contains("mpegh") || codec.contains("mpeg-h") { return "MPEG-H" }
        if codec.contains("pgs") || codec.contains("hdmv") { return "PGS" }
        if codec.contains("subrip") || codec == "srt" { return "SRT" }
        if codec.contains("ass") || codec.contains("ssa") { return "SSA" }
        if codec.contains("webvtt") || codec == "vtt" { return "VTT" }
        if codec.contains("ttml") { return "TTML" }
        if codec.contains("mov_text") || codec.contains("tx3g") { return "TX3G" }
        if codec.contains("dvb") { return "DVB" }
        return raw
    }

    private func clearPlaybackError() {
        errorStateLock.lock()
        recentPlaybackLogs.removeAll(keepingCapacity: true)
        _currentErrorMessage = nil
        errorStateLock.unlock()
    }

    private func appendPlaybackLog(prefix: String, level: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard level == "warn" || level == "error" || level == "fatal" else { return }

        let formatted = "[\(prefix)] \(trimmed)"
        errorStateLock.lock()
        recentPlaybackLogs.append(formatted)
        if recentPlaybackLogs.count > 4 {
            recentPlaybackLogs.removeFirst(recentPlaybackLogs.count - 4)
        }
        errorStateLock.unlock()
    }

    private func setPlaybackError(_ fallback: String) {
        let trimmedFallback = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
        errorStateLock.lock()
        var parts = recentPlaybackLogs.suffix(3)
        if !trimmedFallback.isEmpty && !parts.contains(trimmedFallback) {
            parts.append(trimmedFallback)
        }
        _currentErrorMessage = parts.isEmpty ? "Unable to play this stream." : parts.joined(separator: "\n")
        errorStateLock.unlock()
    }

    // MARK: - Event Loop

    private func readEvents() {
        eventQueue.async { [weak self] in
            guard let self, let mpv = self.mpv else { return }

            var needsStateRefresh = false
            while true {
                let event = mpv_wait_event(mpv, 0)
                guard let eventPtr = event else { break }
                if eventPtr.pointee.event_id == MPV_EVENT_NONE { break }

                switch eventPtr.pointee.event_id {
                case MPV_EVENT_PROPERTY_CHANGE:
                    needsStateRefresh = true
                case MPV_EVENT_START_FILE:
                    if let data = eventPtr.pointee.data {
                        self.eventPlaylistEntryId = data.assumingMemoryBound(to: mpv_event_start_file.self).pointee.playlist_entry_id
                    }
                case MPV_EVENT_FILE_LOADED:
                    let entryId = self.eventPlaylistEntryId
                    DispatchQueue.main.async {
                        guard self.mpv != nil, !self.isDetachedFromPlayerUI,
                              self.isCurrentPlaylistEvent(entryId) else { return }
                        self.clearPlaybackError()
                        self.hasLoadedCurrentFile = true
                        self.isPlayerLoading = false
                        self.finishMPVRestoreIfNeeded()
#if targetEnvironment(simulator)
                        self.startRenderPump()
#endif
                        self.updateState()
#if targetEnvironment(simulator)
                        self.scheduleRender(force: true)
#endif
                        self.publishNowPlayingForPlaybackSession()
                        self.logCurrentAudioOutput()
#if DEBUG && !targetEnvironment(simulator)
                        // No URLs or playback credentials are included in this device diagnostic.
                        let knownDecoders = ["videotoolbox", "videotoolbox-copy", "no", "none"]
                        let decoder = self.getString("hwdec-current").flatMap { knownDecoders.contains($0) ? $0 : nil } ?? "unreported"
                        NSLog("[NuvioMPV] hwdec=%@ thermalState=%ld", decoder, ProcessInfo.processInfo.thermalState.rawValue)
#endif
                        self.tryAirPlayForCurrentRoute()
                    }
                case MPV_EVENT_PLAYBACK_RESTART:
                    DispatchQueue.main.async {
                        self.updateState()
                        self.publishNowPlayingForPlaybackSession()
                    }
                case MPV_EVENT_END_FILE:
                    if let data = eventPtr.pointee.data {
                        let endFile = UnsafePointer<mpv_event_end_file>(OpaquePointer(data)).pointee
                        if endFile.reason == MPV_END_FILE_REASON_ERROR {
                            let errorText = String(cString: mpv_error_string(endFile.error))
                            let entryId = endFile.playlist_entry_id
                            DispatchQueue.main.async {
                                guard self.mpv != nil, !self.isDetachedFromPlayerUI,
                                      self.isCurrentPlaylistEvent(entryId) else { return }
                                self.setPlaybackError("[mpv] \(errorText)")
                                self.tryAirPlayForCurrentRoute()
                            }
                        }
                    }
#if targetEnvironment(simulator)
                    DispatchQueue.main.async {
                        self.updateState()
                        self.scheduleRender(force: true)
                        if self.isPlayerEnded || !self.isPlayerPlaying {
                            self.stopRenderPump()
                        }
                    }
#endif
                case MPV_EVENT_SHUTDOWN:
                    return
                case MPV_EVENT_LOG_MESSAGE:
                    if let msg = UnsafeMutablePointer<mpv_event_log_message>(OpaquePointer(eventPtr.pointee.data)) {
                        let prefix = String(cString: msg.pointee.prefix!)
                        let level = String(cString: msg.pointee.level!)
                        let text = String(cString: msg.pointee.text!)
                        self.appendPlaybackLog(prefix: prefix, level: level, text: text)
                        print("[MPV][\(prefix)] \(level): \(text)", terminator: "")
                    }
                default:
                    break
                }
            }
            if needsStateRefresh { DispatchQueue.main.async { self.updateState() } }
        }
    }

    private func isCurrentPlaylistEvent(_ entryId: Int64?) -> Bool {
        guard let entryId, let value = getString("playlist-pos"), let index = Int(value), index >= 0,
              let valueID = getString("playlist/\(index)/id"), let selectedID = Int64(valueID) else { return true }
        return selectedID == entryId
    }

    // MARK: - MPV Helpers

    private func command(_ command: String, args: [String?] = [], checkForErrors: Bool = true) {
        guard mpv != nil else { return }
        var cargs = makeCArgs(command, args).map { $0.flatMap { UnsafePointer<CChar>(strdup($0)) } }
        defer { for ptr in cargs where ptr != nil { free(UnsafeMutablePointer(mutating: ptr!)) } }
        let ret = mpv_command(mpv, &cargs)
        if checkForErrors { checkError(ret) }
    }

    private func makeCArgs(_ command: String, _ args: [String?]) -> [String?] {
        var strArgs = args
        strArgs.insert(command, at: 0)
        strArgs.append(nil)
        return strArgs
    }

    private func getDouble(_ name: String) -> Double {
        guard mpv != nil else { return 0.0 }
        var data = Double()
        mpv_get_property(mpv, name, MPV_FORMAT_DOUBLE, &data)
        return data
    }

    private func getString(_ name: String) -> String? {
        guard mpv != nil else { return nil }
        let cstr = mpv_get_property_string(mpv, name)
        let str: String? = cstr == nil ? nil : String(cString: cstr!)
        mpv_free(cstr)
        return str
    }

    private func getFlag(_ name: String) -> Bool {
        guard mpv != nil else { return false }
        var data = Int64()
        mpv_get_property(mpv, name, MPV_FORMAT_FLAG, &data)
        return data > 0
    }

    private func setFlag(_ name: String, _ flag: Bool) {
        guard mpv != nil else { return }
        var data: Int = flag ? 1 : 0
        mpv_set_property(mpv, name, MPV_FORMAT_FLAG, &data)
    }

    private func setStringProperty(_ name: String, _ value: String) {
        guard mpv != nil else { return }
        checkError(mpv_set_property_string(mpv, name, value))
    }

    private func setVideoEqualizer(_ name: String, _ value: Int) {
        guard mpv != nil else { return }
        var clamped = Int64(max(-100, min(100, value)))
        checkError(mpv_set_property(mpv, name, MPV_FORMAT_INT64, &clamped))
    }

    private func getInt(_ name: String) -> Int {
        guard mpv != nil else { return 0 }
        var data = Int64()
        mpv_get_property(mpv, name, MPV_FORMAT_INT64, &data)
        return Int(data)
    }

    private func logCurrentAudioOutput() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, self.mpv != nil else { return }
            let currentAo = self.getString("current-ao") ?? "unknown"
            let channels = self.getString("audio-out-params/hr-channels")
                ?? self.getString("audio-params/hr-channels")
                ?? "unknown"
            let channelCount = self.getInt("audio-out-params/channel-count")
            let codec = self.getString("audio-codec-name") ?? "unknown"
            print("[MPV] Audio output: ao=\(currentAo), channels=\(channels), channelCount=\(channelCount), codec=\(codec)")
        }
    }

    private func checkError(_ status: CInt) {
        if status < 0 {
            print("[MPV] API error: \(String(cString: mpv_error_string(status)))")
        }
    }

    private func sanitizeRequestHeaders(_ headers: [String: String]) -> [String: String] {
        guard !headers.isEmpty else { return [:] }

        var sanitized: [String: String] = [:]
        sanitized.reserveCapacity(headers.count)
        headers.forEach { rawKey, rawValue in
            let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
            let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else { return }
            guard key.caseInsensitiveCompare("Range") != .orderedSame else { return }
            sanitized[key] = value
        }
        return sanitized
    }

    private func applyRequestHeaders(_ headers: [String: String]) {
        guard mpv != nil else { return }
        if headers.isEmpty {
            checkError(mpv_set_property_string(mpv, "http-header-fields", ""))
            return
        }

        let serialized = headers
            .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
            .map { key, value in
                let escapedValue = value
                    .replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: ",", with: "\\,")
                return "\(key): \(escapedValue)"
            }
            .joined(separator: ",")
        checkError(mpv_set_property_string(mpv, "http-header-fields", serialized))
    }

    private func refreshImmersiveSystemUI() {
        setNeedsUpdateOfHomeIndicatorAutoHidden()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        setNeedsStatusBarAppearanceUpdate()

        var currentParent = parent
        while let controller = currentParent {
            controller.setNeedsUpdateOfHomeIndicatorAutoHidden()
            controller.setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
            controller.setNeedsStatusBarAppearanceUpdate()
            if let rootController = controller as? RootComposeViewController {
                rootController.refreshImmersiveSystemUI()
            }
            currentParent = controller.parent
        }
    }
}

// The user taps Apple's real control; no private subview traversal.
private final class AirPlayRouteControl: AVRoutePickerView, AVRoutePickerViewDelegate {
    var observer: (any NuvioAirPlayPickerObserver)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        delegate = self
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.height, bounds.width) / 2
    }

    func routePickerViewWillBeginPresentingRoutes(_ routePickerView: AVRoutePickerView) {
        observer?.onPresentingChanged(presenting: true)
        MPVPlayerViewController.currentAirPlayOwner?.prepareAirPlayPicker()
    }

    func routePickerViewDidEndPresentingRoutes(_ routePickerView: AVRoutePickerView) {
        MPVPlayerViewController.currentAirPlayOwner?.finishAirPlayPicker()
        observer?.onPresentingChanged(presenting: false)
    }
}

// MARK: - Bridge Creator (implements Kotlin protocol)

final class MPVPlayerBridgeCreator: NSObject, NuvioPlayerBridgeCreator {
    func createBridge() -> any NuvioPlayerBridge {
        return MPVPlayerBridgeImpl()
    }

    func createAirPlayRoutePicker(observer: any NuvioAirPlayPickerObserver) -> UIView {
        let picker = AirPlayRouteControl(frame: .zero)
        picker.observer = observer
        picker.prioritizesVideoDevices = true
        picker.tintColor = .white
        picker.activeTintColor = .systemBlue
        picker.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        picker.clipsToBounds = true
        picker.accessibilityLabel = "AirPlay"
        return picker
    }
}

// MARK: - Registration (called from Swift app startup)

enum NuvioPlayerRegistration {
    static func register() {
        NuvioPlayerBridgeFactory.shared.registerFactory(creator: MPVPlayerBridgeCreator())
    }
}
