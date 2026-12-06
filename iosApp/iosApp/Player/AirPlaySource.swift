import Foundation

// A candidate, not proof of receiver compatibility. AVPlayer validates the actual media.
// Never rewrite signature-bearing URLs or attempt to recreate request-header authentication.
enum AirPlaySource {
    static func directURL(_ raw: String, audioURL: String?, headers: [String: String]) -> URL? {
        guard audioURL?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false,
              headers.isEmpty,
              let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.absoluteString == raw else { return nil }
        switch url.pathExtension.lowercased() {
        case "mkv", "avi", "flv", "webm", "mpd", "ts", "torrent", "m2ts", "wmv", "mp3", "m4a", "aac", "flac", "ogg": return nil
        default: return url  // Includes HLS, MP4/MOV and opaque signed HTTPS endpoints.
        }
    }

    // Without a shared VOD timeline, retain the native live edge; never seek by
    // position on a live or unknown-duration item.
    static func resumePosition(_ position: Double?, duration: Double) -> Double? {
        guard let position, position.isFinite, position > 0,
              duration.isFinite, duration > 0 else { return nil }
        return min(position, max(0, duration - 0.1))
    }

    static func milliseconds(_ seconds: Double) -> Int64? {
        let value = seconds * 1000
        guard value.isFinite, value >= 0, value < Double(Int64.max) else { return nil }
        return Int64(value)
    }
}
