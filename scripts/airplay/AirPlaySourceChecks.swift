import Foundation

@main
struct AirPlaySourceChecks {
    static func main() {
        let signed = "https://playback.example.invalid/live/index.m3u8?e=123&s=a%2Bb%2F9%3D"
        let opaque = "https://playback.example.invalid/bare?signature=a%2Fb"
        precondition(AirPlaySource.directURL(signed, audioURL: nil, headers: [:])?.absoluteString == signed)
        precondition(AirPlaySource.directURL(opaque, audioURL: nil, headers: [:])?.absoluteString == opaque)
        precondition(AirPlaySource.directURL("https://playback.example.invalid/a.MP4", audioURL: "", headers: [:]) != nil)
        for value in [
            "http://example.invalid/video.m3u8", "magnet:?xt=abc",
            "https://user:pass@example.invalid/x.mp4", "https:///missing-host",
            "https://example.invalid/x.mkv", "https://example.invalid/x.mpd", "https://example.invalid/x.m4a",
        ] {
            precondition(AirPlaySource.directURL(value, audioURL: nil, headers: [:]) == nil)
        }
        precondition(AirPlaySource.directURL(signed, audioURL: nil, headers: ["Referer": "https://example.invalid"]) == nil)
        precondition(AirPlaySource.directURL(signed, audioURL: "https://example.invalid/audio", headers: [:]) == nil)
        precondition(AirPlaySource.resumePosition(120, duration: 200) == 120)
        precondition(AirPlaySource.resumePosition(300, duration: 200) == 199.9)
        precondition(AirPlaySource.resumePosition(120, duration: .infinity) == nil)
        precondition(AirPlaySource.resumePosition(120, duration: .nan) == nil)
        precondition(AirPlaySource.resumePosition(.nan, duration: 200) == nil)
        precondition(AirPlaySource.milliseconds(0) == 0)
        precondition(AirPlaySource.milliseconds(2.5) == 2500)
        precondition(AirPlaySource.milliseconds(.infinity) == nil)
        precondition(AirPlaySource.milliseconds(-1) == nil)
        precondition(AirPlaySource.milliseconds(Double.greatestFiniteMagnitude) == nil)
        let mp4 = "https://playback.example.invalid/movie.mp4?a=%2B"
        let other = "https://playback.example.invalid/second.m3u8"
        precondition(AirPlaySource.orderedAlternatives([opaque, mp4, other, signed, mp4, "http://example.invalid/x"], excluding: signed).map(\.absoluteString) == [other, mp4, opaque])
        precondition(AirPlaySource.sameTimeline(100, 102))
        precondition(!AirPlaySource.sameTimeline(100, 103))
        precondition(AirPlaySource.canUseAlternate(position: 24, originalDuration: 100, alternateDuration: 101))
        precondition(!AirPlaySource.canUseAlternate(position: 24, originalDuration: 100, alternateDuration: 300))
        precondition(!AirPlaySource.canUseAlternate(position: 0, originalDuration: .infinity, alternateDuration: 120))
        precondition(AirPlaySource.canUseAlternate(position: 0, originalDuration: 0, alternateDuration: 120))
        precondition(!AirPlaySource.canUseAlternate(position: 88, originalDuration: 0, alternateDuration: 120))
        precondition(AirPlaySource.handoffPosition(localPosition: 0, resumeMs: 42_000, resumeFraction: 0, duration: 120, candidateDuration: 120) == 42)
        precondition(AirPlaySource.handoffPosition(localPosition: 0, resumeMs: 0, resumeFraction: 0.25, duration: 120, candidateDuration: 120) == 30)
        precondition(AirPlaySource.handoffPosition(localPosition: 45, resumeMs: 1_000, resumeFraction: 0, duration: 120, candidateDuration: 120) == 45)
        precondition(!AirPlaySource.canUseAlternate(position: 0, originalDuration: 120, alternateDuration: .infinity))
        precondition(AirPlaySource.languageKey("eng") == AirPlaySource.languageKey("en-GB"))
        precondition(AirPlaySource.languageKey("spa") == AirPlaySource.languageKey("es_MX"))
        precondition(!AirPlayLocalReturn.canReturn(airPlayAudioSelected: true, isBackground: false))
        precondition(!AirPlayLocalReturn.canReturn(airPlayAudioSelected: false, isBackground: true))
        precondition(AirPlayLocalReturn.canReturn(airPlayAudioSelected: false, isBackground: false))
        var local = AirPlayLocalReturn(positionMs: 143_000, play: true)
        local.beginOpening(withLatestIntent: true)
        local.updatePlay(false)
        local.updatePosition(156_000)
        precondition(local.isOpening && !local.play && local.positionMs == 156_000)
        local.updatePlay(true)
        local.updatePosition(-42)
        precondition(local.play && local.positionMs == 0)
        print("AirPlay source eligibility and timeline checks passed")
    }
}
