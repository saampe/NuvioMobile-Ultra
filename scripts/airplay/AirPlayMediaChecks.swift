import AVFoundation
import CoreVideo
import Foundation

@main
struct AirPlayMediaChecks {
    @MainActor static func main() async throws {
        let argv = CommandLine.arguments
        precondition(argv.count == 4)
        try await check(URL(fileURLWithPath: argv[1]), expectedVideo: true)
        try await check(URL(fileURLWithPath: argv[2]), expectedVideo: false)
        guard let hls = URL(string: argv[3]) else { throw CocoaError(.fileReadInvalidFileName) }
        try await checkItem(AVPlayerItem(url: hls), expectedVideo: true)
        print("AVFoundation checks passed: H.264/AAC MP4 decodes, audio-only is rejected, H.264/AAC MPEG-TS HLS is ready with video")
    }

    @MainActor private static func check(_ url: URL, expectedVideo: Bool) async throws {
        let asset = AVURLAsset(url: url)
        let videos = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        precondition(!audio.isEmpty)
        precondition((!videos.isEmpty) == expectedVideo)
        if let track = videos.first {
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
            ])
            precondition(reader.canAdd(output))
            reader.add(output)
            precondition(reader.startReading())
            precondition(output.copyNextSampleBuffer() != nil)
            reader.cancelReading()
        }
        try await checkItem(AVPlayerItem(asset: asset), expectedVideo: expectedVideo)
    }

    @MainActor private static func checkItem(_ item: AVPlayerItem, expectedVideo: Bool) async throws {
        let player = AVPlayer(playerItem: item)
        for _ in 0..<200 {
            if item.status == .failed { throw item.error ?? CocoaError(.fileReadCorruptFile) }
            if item.status == .readyToPlay && AirPlayVideoEvidence.hasVideo(item) == expectedVideo {
                player.replaceCurrentItem(with: nil)
                return
            }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        fatalError("AVPlayerItem did not reach expected readiness and video classification")
    }
}
