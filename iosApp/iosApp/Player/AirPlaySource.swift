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

    /// The caller has already restricted these to the same content and add-on.
    /// Rank direct HLS/static Apple containers before unspecified HTTPS endpoints.
    static func orderedAlternatives(_ raw: [String], excluding current: String) -> [URL] {
        var seen = Set([current])
        let candidates: [(order: Int, url: URL)] = raw.prefix(12).enumerated().compactMap { offset, value in
            guard seen.insert(value).inserted, let url = directURL(value, audioURL: nil, headers: [:]) else { return nil }
            let rank: Int
            switch url.pathExtension.lowercased() {
            case "m3u8": rank = 0
            case "mp4", "mov", "m4v": rank = 1
            default: rank = 2
            }
            return (rank * 12 + offset, url)
        }
        return candidates.sorted { $0.order < $1.order }.prefix(3).map { $0.url }
    }

    static func sameTimeline(_ source: Double, _ alternate: Double) -> Bool {
        source.isFinite && alternate.isFinite && source > 0 && alternate > 0
            && abs(source - alternate) <= 2
    }

    static func canUseAlternate(position: Double, originalDuration: Double, alternateDuration: Double) -> Bool {
        guard position.isFinite, position >= 0,
              alternateDuration.isFinite, alternateDuration > 0 else { return false }
        // A primary that failed before it ever opened has no duration. A matching
        // saved position greater than one second always requires a credible timeline.
        return (position <= 1 && originalDuration != .infinity)
            || sameTimeline(originalDuration, alternateDuration)
    }

    static func handoffPosition(localPosition: Double, resumeMs: Int64, resumeFraction: Float,
                                duration: Double, candidateDuration: Double) -> Double {
        guard localPosition.isFinite, localPosition >= 0 else { return .nan }
        if localPosition > 1 { return localPosition }
        if resumeMs > 0 { return Double(resumeMs) / 1000 }
        if resumeFraction.isFinite && resumeFraction > 0 {
            let span = duration.isFinite && duration > 0 ? duration : candidateDuration
            return span.isFinite && span > 0 ? span * Double(min(resumeFraction, 1)) : .nan
        }
        return localPosition
    }

    static func languageKey(_ tag: String) -> String {
        let base = tag.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? ""
        switch base {
        case "eng": return "en"
        case "spa": return "es"
        case "swe": return "sv"
        case "fra", "fre": return "fr"
        case "deu", "ger": return "de"
        case "jpn": return "ja"
        case "por": return "pt"
        default: return base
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
