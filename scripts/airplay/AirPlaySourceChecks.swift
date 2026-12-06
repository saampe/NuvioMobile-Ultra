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
        print("AirPlay source eligibility and timeline checks passed")
    }
}
