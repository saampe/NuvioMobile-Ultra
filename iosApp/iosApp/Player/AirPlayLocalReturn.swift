import Foundation

/// Intent captured when the external session releases the media. User commands
/// received while MPV opens must win over the original snapshot.
struct AirPlayLocalReturn {
    var positionMs: Int64?
    var play: Bool
    var isOpening = false

    mutating func beginOpening(withLatestIntent intent: Bool) {
        play = intent
        isOpening = true
    }

    mutating func updatePlay(_ intent: Bool) {
        play = intent
    }

    mutating func updatePosition(_ positionMs: Int64) {
        self.positionMs = max(0, positionMs)
    }

    static func canReturn(airPlayAudioSelected: Bool, isBackground: Bool) -> Bool {
        !airPlayAudioSelected && !isBackground
    }
}
