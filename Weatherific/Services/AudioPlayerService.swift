//
//  AudioPlayerService.swift
//  Weatherific
//

import AVFoundation
import Observation

/// Plays 30-second track previews when Spotify provides one.
@Observable
final class AudioPlayerService {
    private(set) var isPlaying = false
    private(set) var currentTrackId: String?
    private(set) var currentProgress: Double = 0   // 0…1

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    func togglePlayPause(trackId: String, previewURL: URL?) {
        if currentTrackId == trackId, let player {
            isPlaying ? player.pause() : player.play()
            isPlaying.toggle()
        } else if let previewURL {
            play(trackId: trackId, url: previewURL)
        }
    }

    func stop() {
        player?.pause()
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        player = nil
        timeObserver = nil
        endObserver = nil
        isPlaying = false
        currentTrackId = nil
        currentProgress = 0
    }

    func isTrackPlaying(_ trackId: String) -> Bool {
        currentTrackId == trackId && isPlaying
    }

    func isCurrentTrack(_ trackId: String) -> Bool {
        currentTrackId == trackId
    }

    private func play(trackId: String, url: URL) {
        stop()
        // Activate the audio session only when we actually play, so opening the app
        // doesn't interrupt music the user already has playing.
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)

        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self, let duration = self.player?.currentItem?.duration.seconds, duration.isFinite, duration > 0 else { return }
                self.currentProgress = time.seconds / duration
            }
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        self.player = player
        currentTrackId = trackId
        isPlaying = true
        player.play()
    }
}
