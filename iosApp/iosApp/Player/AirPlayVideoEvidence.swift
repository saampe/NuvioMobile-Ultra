import AVFoundation

enum AirPlayVideoEvidence {
    // AVPlayerItem can acquire video track metadata after readyToPlay for adaptive media.
    // Neither this nor isExternalPlaybackActive proves that a physical screen drew a frame.
    static func hasVideo(_ item: AVPlayerItem) -> Bool {
        let size = item.presentationSize
        return (size.width > 0 && size.height > 0)
            || item.tracks.contains { $0.isEnabled && $0.assetTrack?.mediaType == .video }
    }
}
