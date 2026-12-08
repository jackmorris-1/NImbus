//
//  MusicRecommendationViewModel.swift
//  Weatherific
//

import Foundation
import OSLog
import Observation
import UIKit

/// Songs for the current weather. One instance is shared by every music view
/// on screen, so the album-art background, the top bar and the list agree.
@Observable
final class MusicRecommendationViewModel {
    private(set) var tracks: [SpotifyTrack] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    /// e.g. "Rainy evening · mellow & cozy"
    private(set) var currentMood = ""
    /// 0…0.5 extra darkening for the full-screen cover, so white type stays readable on bright art.
    private(set) var heroDim: Double = 0

    let audioPlayer = AudioPlayerService()

    private let recommender: MusicRecommender
    private let spotify: SpotifyServiceProtocol

    // MARK: Demo mode (launch with `-demoTracks`) — for recording the portfolio hero.
    // Refresh rotates through these songs in order; two normal picks fill out the list.
    // `album` picks the release whose cover we want (several songs exist on more than one).
    private static let demoQueries: [(track: String, artist: String, album: String)] = [
        ("Make Me Feel", "oskar med k", "Make Me Feel"),
        ("How many miles", "Mk.gee", "Two Star & The Dream Police"),
        ("Bando", "fedo DJ", "Bando"),
    ]
    private let demoMode = ProcessInfo.processInfo.arguments.contains("-demoTracks")
    private var demoTracks: [SpotifyTrack] = []
    private var demoExtras: [SpotifyTrack] = []
    private var demoIndex = 0
    private var vibeKey: String?
    private var shownTrackIDs: Set<String> = []
    private var requestID = 0

    init(spotifyService: SpotifyServiceProtocol = SpotifyService()) {
        recommender = MusicRecommender(service: spotifyService)
        spotify = spotifyService
    }

    /// Loads songs for this weather. Safe to call from several views and on every
    /// appearance: it only hits Spotify when the weather's vibe actually changes.
    func fetchRecommendations(weather: HourlyWeatherPoint) async {
        let vibe = WeatherVibe(weather: weather)
        if vibe.key == vibeKey && (isLoading || !tracks.isEmpty) { return }
        shownTrackIDs = []
        await load(vibe)
    }

    /// Starts over for this weather, e.g. after signing in or out of Spotify.
    func reload(weather: HourlyWeatherPoint) async {
        shownTrackIDs = []
        vibeKey = nil
        await load(WeatherVibe(weather: weather))
    }

    /// Swaps in a fresh set of songs for the same weather.
    func refresh(weather: HourlyWeatherPoint) async {
        guard !isLoading else { return }
        let vibe = WeatherVibe(weather: weather)
        if vibe.key != vibeKey { shownTrackIDs = [] }
        await load(vibe)
    }

    private func load(_ vibe: WeatherVibe) async {
        guard SpotifyConfig.hasValidCredentials else {
            errorMessage = SpotifyError.notConfigured.errorDescription
            return
        }

        requestID += 1
        let request = requestID
        vibeKey = vibe.key
        currentMood = vibe.mood
        isLoading = true
        errorMessage = nil
        defer { if request == requestID { isLoading = false } }

        do {
            let picks = demoMode ? try await demoPicks(for: vibe) : try await recommender.recommend(for: vibe, excluding: shownTrackIDs)
            guard request == requestID else { return }   // a newer request superseded this one
            // Start the big cover downloading now so the background appears with the list.
            ArtworkCache.shared.prefetch(picks.prefix(1).compactMap(\.album.bestImageURL) + picks.compactMap(\.album.thumbnailURL))
            tracks = picks
            if let url = picks.first?.album.analysisImageURL,
               let features = await AlbumArtAnalyzer.shared.features(for: url) {
                heroDim = min(0.5, max(0, (features.centerBrightness - 0.4) * 1.1))
            } else {
                heroDim = 0
            }
            shownTrackIDs.formUnion(picks.map(\.id))
            if picks.isEmpty { errorMessage = "Couldn't find songs for this weather. Try refreshing." }
        } catch {
            guard request == requestID else { return }
            AppLogger.music.error("Recommendations failed: \(error.localizedDescription, privacy: .public)")
            // Keep showing the previous songs if a refresh fails.
            if tracks.isEmpty {
                errorMessage = error.localizedDescription
                vibeKey = nil
            }
        }
    }

    /// Demo mode: the chosen songs, rotated one step per refresh, then two normal picks.
    private func demoPicks(for vibe: WeatherVibe) async throws -> [SpotifyTrack] {
        if demoTracks.isEmpty {
            for q in Self.demoQueries {
                let found = try await spotify.searchTracks("track:\(q.track) artist:\(q.artist)", limit: 10)
                let match = found.first { $0.name.caseInsensitiveCompare(q.track) == .orderedSame && $0.album.name == q.album }
                    ?? found.first { $0.name.localizedCaseInsensitiveContains(q.track) } ?? found.first
                if let match { demoTracks.append(match) }
                else { AppLogger.music.error("Demo track not found: \(q.track, privacy: .public)") }
            }
            let normal = try await recommender.recommend(for: vibe, excluding: Set(demoTracks.map(\.id)))
            demoExtras = Array(normal.prefix(2))
        } else if !tracks.isEmpty {
            demoIndex = (demoIndex + 1) % max(1, demoTracks.count)
        }
        let rotated = Array(demoTracks[demoIndex...] + demoTracks[..<demoIndex])
        return rotated + demoExtras
    }

    // MARK: - Playback

    func togglePlayPause(for track: SpotifyTrack) {
        audioPlayer.togglePlayPause(trackId: track.id, previewURL: track.previewUrl.flatMap(URL.init(string:)))
    }

    /// Opens the track on Spotify; the universal link opens the Spotify app when it's installed.
    func openTrack(_ track: SpotifyTrack) {
        guard let url = track.webURL else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - View helpers

    var displayError: String {
        guard let errorMessage else { return "" }
        return errorMessage
    }

    var hasRecommendations: Bool {
        !tracks.isEmpty && errorMessage == nil
    }
}
