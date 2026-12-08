//
//  MusicRecommender.swift
//  Weatherific
//
//  Turns a WeatherVibe into a handful of songs that sound *and look* like the weather:
//
//  1. Mood pool: search Spotify playlists for the vibe's phrases ("rainy evening", …),
//     drop junk playlists (sleep sounds, study loops), sample tracks from the best ones.
//     A song that shows up in several vibe playlists is a strong mood match.
//  2. Taste pool (when signed in): the listener's top, recent and liked songs, plus a
//     boost for vibe-playlist songs by artists they already love.
//  3. Shortlist by mood + taste, then measure every shortlisted cover (AlbumArt.swift):
//     palette fit with the sky, beauty, legibility under the temperature, calm.
//  4. Final score blends mood, art and taste. The listener's own songs only get in when
//     their cover really fits the weather (we can't hear their mood, but we can see it).
//  5. The #1 song becomes the full-screen background, so it's chosen with extra weight on
//     the art. Then fill the rest: one per artist, one per album, at most 2 of their own.
//
//  If no playlists come back, fall back to genre searches matched to the vibe's energy.
//

import Foundation
import OSLog

final class MusicRecommender {
    private let service: SpotifyServiceProtocol
    private let artAnalyzer: AlbumArtAnalyzer
    /// Playlist search results per phrase; reused on refresh so only track sampling repeats.
    private var playlistCache: [String: [SpotifyPlaylist]] = [:]

    private let playlistsPerPhrase = 3
    private let tracksPerPlaylist = 50
    private let minimumPopularity = 30
    private let shortlistSize = 60
    private let maxPersonalCandidates = 60
    private let maxPersonalPicks = 2
    private let playableDuration = 90_000...480_000   // 1.5–8 min: skips intros, skits and hour-long mixes

    init(service: SpotifyServiceProtocol, artAnalyzer: AlbumArtAnalyzer = .shared) {
        self.service = service
        self.artAnalyzer = artAnalyzer
    }

    func recommend(for vibe: WeatherVibe, count: Int = 5, excluding excluded: Set<String> = []) async throws -> [SpotifyTrack] {
        let clock = ContinuousClock()
        let start = clock.now
        async let tasteResult = service.userTaste()
        let playlists = try await playlists(for: vibe.searchPhrases)
        let afterSearch = clock.now
        var pool = try await samplePool(from: playlists)
        let afterTracks = clock.now

        if pool.isEmpty {
            AppLogger.music.info("No playlist matches for \(vibe.key, privacy: .public); using genre fallback")
            pool = try await genrePool(for: vibe)
        }

        let taste = await tasteResult
        addTaste(taste, to: &pool)

        let shortlist = shortlist(pool, excluding: excluded)
        let urls = shortlist.compactMap(\.track.album.analysisImageURL)
        let art = await artAnalyzer.features(for: urls)
        AppLogger.music.info("Timing: search \((afterSearch - start).formatted(.units(allowed: [.milliseconds])), privacy: .public), tracks \((afterTracks - afterSearch).formatted(.units(allowed: [.milliseconds])), privacy: .public), art \((clock.now - afterTracks).formatted(.units(allowed: [.milliseconds])), privacy: .public) (\(art.count)/\(urls.count) covers)")

        let scored = shortlist.map { candidate -> Scored in
            let artScore = candidate.track.album.analysisImageURL
                .flatMap { art[$0] }
                .map { AlbumArtScore.score($0, for: vibe) }
            return Scored(candidate: candidate, art: artScore)
        }

        let picks = pick(count, from: scored, excluding: excluded)
        logPicks(picks, vibe: vibe, playlists: playlists.count, pool: pool.count, analysed: art.count, personalized: !taste.isEmpty)
        return picks.map(\.candidate.track)
    }

    // MARK: - Pools

    private func playlists(for phrases: [String]) async throws -> [SpotifyPlaylist] {
        let results = try await withThrowingTaskGroup(of: (Int, [SpotifyPlaylist]).self) { group in
            for (index, phrase) in phrases.enumerated() {
                group.addTask { (index, try await self.searchPlaylists(phrase)) }
            }
            var results = Array(repeating: [SpotifyPlaylist](), count: phrases.count)
            for try await (index, playlists) in group { results[index] = playlists }
            return results
        }

        // Take a random few of each phrase's top matches, so a refresh can land on different playlists.
        var seen = Set<String>()
        return results.flatMap { matches in
            matches.shuffled().prefix(playlistsPerPhrase).filter { seen.insert($0.id).inserted }
        }
    }

    private func searchPlaylists(_ phrase: String) async throws -> [SpotifyPlaylist] {
        if let cached = playlistCache[phrase] { return cached }
        let matches = try await service.searchPlaylists(phrase, limit: 10)
            .filter { $0.trackCount >= 15 && !Self.isJunk("\($0.name) \($0.description ?? "")") }
            .prefix(5)
        playlistCache[phrase] = Array(matches)
        return Array(matches)
    }

    /// Pulls a random window of tracks from each playlist and counts how many playlists each song appears in.
    private func samplePool(from playlists: [SpotifyPlaylist]) async throws -> [String: Candidate] {
        let service = service
        let limit = tracksPerPlaylist
        let pages = try await withThrowingTaskGroup(of: [SpotifyTrack].self) { group in
            for playlist in playlists {
                let offset = Int.random(in: 0...max(0, playlist.trackCount - limit))
                group.addTask {
                    // One failing playlist shouldn't sink the whole batch.
                    (try? await service.playlistTracks(playlist.id, limit: limit, offset: offset)) ?? []
                }
            }
            return try await group.reduce(into: [[SpotifyTrack]]()) { $0.append($1) }
        }

        var candidates: [String: Candidate] = [:]
        for page in pages {
            for track in Set(page) {
                candidates[track.id, default: Candidate(track: track)].appearances += 1
            }
        }
        return candidates.filter { isGoodSong($0.value.track) }
    }

    private func genrePool(for vibe: WeatherVibe) async throws -> [String: Candidate] {
        var candidates: [String: Candidate] = [:]
        for genre in vibe.fallbackGenres {
            let tracks = try await service.searchTracks("genre:\"\(genre)\"", limit: 30)
            for track in tracks where isGoodSong(track) {
                candidates[track.id] = Candidate(track: track, appearances: 1)
            }
        }
        return candidates
    }

    /// Adds the listener's own songs and marks pool songs by artists they love.
    private func addTaste(_ taste: SpotifyTaste, to pool: inout [String: Candidate]) {
        guard !taste.isEmpty else { return }
        let strongest = max(1, taste.artistWeights.values.max() ?? 1)
        func tasteScore(_ track: SpotifyTrack) -> Double {
            let weight = track.artists.compactMap { $0.id.flatMap { taste.artistWeights[$0] } }.max() ?? 0
            return min(1, weight / strongest * 1.4)
        }

        for (id, candidate) in pool {
            pool[id]?.taste = tasteScore(candidate.track)
        }
        for track in taste.tracks.shuffled().prefix(maxPersonalCandidates)
        where playableDuration.contains(track.durationMs) && !track.artists.contains(where: { Self.isFillerArtist($0.name) }) {
            if pool[track.id] != nil {
                pool[track.id]?.isPersonal = true
                pool[track.id]?.taste = 1
            } else {
                pool[track.id] = Candidate(track: track, appearances: 0, taste: max(0.7, tasteScore(track)), isPersonal: true)
            }
        }
    }

    // MARK: - Ranking

    /// Mood + taste pre-ranking, so we only fetch art for plausible songs.
    private func shortlist(_ pool: [String: Candidate], excluding excluded: Set<String>) -> [Candidate] {
        let ranked = pool.values
            .map { ($0, $0.mood + 0.35 * $0.taste + Double.random(in: 0...0.2)) }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
        let fresh = ranked.filter { !excluded.contains($0.track.id) }
        let general = fresh.filter { !$0.isPersonal }.prefix(shortlistSize)
        let personal = fresh.filter(\.isPersonal).prefix(maxPersonalCandidates)
        var list = Array(general) + Array(personal)
        // Only reuse already-shown songs if the pool ran dry.
        if list.count < 10 { list += ranked.filter { excluded.contains($0.track.id) }.prefix(20) }
        return list
    }

    private func pick(_ count: Int, from scored: [Scored], excluding excluded: Set<String>) -> [Scored] {
        // A personal song only qualifies when its cover clearly fits this weather.
        let eligible = scored.filter { !$0.candidate.isPersonal || ($0.art?.palette ?? 0) >= 0.6 }
        let ranked = eligible
            .map { ($0, $0.score + Double.random(in: 0...0.06)) }
            .sorted { $0.1 > $1.1 }
            .map(\.0)

        var picks: [Scored] = []
        var artists = Set<String>()
        var albums = Set<String>()
        var titles = Set<String>()
        var personalCount = 0

        func take(_ item: Scored) -> Bool {
            let track = item.candidate.track
            let artist = track.artists.first?.name.lowercased() ?? ""
            let album = track.album.id ?? track.album.name.lowercased()
            let title = Self.baseTitle(track.name) + "|" + artist
            guard !artists.contains(artist), !albums.contains(album), !titles.contains(title) else { return false }
            if item.candidate.isPersonal && personalCount >= maxPersonalPicks { return false }
            artists.insert(artist); albums.insert(album); titles.insert(title)
            if item.candidate.isPersonal { personalCount += 1 }
            picks.append(item)
            return true
        }

        // Hero: fills the screen, so the art matters most, it must be calm, and the
        // temperature must stay readable on it.
        // Any shortlisted song that fits the mood well enough can be the hero, so a great
        // cover a few places down the mood ranking still gets its chance.
        let moodOK = ranked.filter { $0.candidate.mood >= 0.45 || $0.candidate.isPersonal }
        // The background dims itself to the cover's brightness (MinimalMusicWidget), so a
        // bright cover that truly fits the sky is fine; a busy center still isn't.
        func heroReady(_ item: Scored, palette minimumPalette: Double, legibility minimumLegibility: Double) -> Bool {
            guard let art = item.art else { return false }
            return art.palette >= minimumPalette && art.legibility >= minimumLegibility
                && art.calm >= 0.4 && art.fullScreenCrop >= 0.5
        }
        // Prefer a cover that clearly belongs to this sky; relax only if none does.
        let tiers: [(palette: Double, legibility: Double)] = [(0.6, 0.2), (0.4, 0.2), (0.0, 0.5)]
        let heroPool = tiers.lazy
            .map { tier in moodOK.filter { heroReady($0, palette: tier.palette, legibility: tier.legibility) } }
            .first { !$0.isEmpty } ?? []
        if let hero = (heroPool.isEmpty ? Array(ranked.prefix(25)) : heroPool)
            .max(by: { $0.heroScore < $1.heroScore }) {
            _ = take(hero)
        }
        for item in ranked where picks.count < count {
            _ = take(item)
        }
        return picks
    }

    // MARK: - Filters

    private func isGoodSong(_ track: SpotifyTrack) -> Bool {
        // Unknown popularity (field removed for some apps) passes.
        (track.popularity ?? minimumPopularity) >= minimumPopularity
            && playableDuration.contains(track.durationMs)
            && !track.artists.contains { Self.isFillerArtist($0.name) }
            && track.album.analysisImageURL != nil
    }

    /// Playlists of background noise rather than songs.
    private static func isJunk(_ text: String) -> Bool {
        text.range(of: #"sleep|asmr|white noise|rain sounds|sounds of|meditation|study|lo-?fi|ambien(ce|t)|binaural|\d+\s?hz|relaxing music|spa\b"#,
                   options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Stock "mood music" acts that flood vibe playlists ("Cozy Coffee Shop", "Relaxing Jazz Piano", …).
    private static func isFillerArtist(_ name: String) -> Bool {
        name.range(of: #"\b(cozy|relaxing|sleep|lo-?fi|ambience|coffee shop|study|meditation|nature sounds|rain sounds|jazz piano|chillhop|bgm)\b"#,
                   options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// "Silver Springs - 2004 Remaster" → "silver springs", so remasters don't count as different songs.
    private static func baseTitle(_ name: String) -> String {
        name.lowercased()
            .replacingOccurrences(of: #"\s*[\(\[\-].*$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private func logPicks(_ picks: [Scored], vibe: WeatherVibe, playlists: Int, pool: Int, analysed: Int, personalized: Bool) {
        let lines = picks.enumerated().map { index, item in
            let head = "\(index == 0 ? "★ " : "  ")\(item.candidate.track.name) — \(item.candidate.track.artistNames)"
            let scores = String(format: "score %.2f · mood %.2f · taste %.2f", item.score, item.candidate.mood, item.candidate.taste)
            guard let a = item.art else { return "\(head)  [\(scores) · art not measured]" }
            return "\(head)  [\(scores) · " + String(format: "art %.2f (palette %.2f, calm %.2f, legible %.2f, beauty %.2f, crop %.2f)]",
                                                         a.total, a.palette, a.calm, a.legibility, a.beauty, a.fullScreenCrop)
        }
        AppLogger.music.info("""
            \(vibe.mood, privacy: .public) [\(vibe.key, privacy: .public)] \
            \(personalized ? "personalized" : "general", privacy: .public): \
            \(playlists) playlists, \(pool) candidates, \(analysed) covers measured
            \(lines.joined(separator: "\n"), privacy: .public)
            """)
    }
}

private struct Candidate {
    let track: SpotifyTrack
    var appearances = 0
    /// 0…1: how much the listener likes this artist / song.
    var taste: Double = 0
    /// From the listener's own top / recent / liked songs.
    var isPersonal = false

    /// 0…1 mood match: each extra vibe playlist a song appears in counts a lot; popularity breaks ties.
    var mood: Double {
        let popularity = Double(track.popularity ?? 50) / 100
        if appearances == 0 { return 0.25 + 0.15 * popularity }   // personal song, mood unknown
        return min(1, 0.35 + Double(appearances - 1) * 0.25 + 0.3 * popularity)
    }
}

private struct Scored {
    let candidate: Candidate
    let art: AlbumArtScore.Breakdown?

    private var artTotal: Double { art?.total ?? 0.3 }

    var score: Double {
        candidate.isPersonal
            ? 0.25 * candidate.mood + 0.55 * artTotal + 0.2 * candidate.taste
            : 0.45 * candidate.mood + 0.4 * artTotal + 0.15 * candidate.taste
    }

    /// The full-screen pick leans harder on the cover.
    var heroScore: Double {
        0.25 * score + 0.35 * artTotal * (0.6 + 0.4 * (art?.fullScreenCrop ?? 0.5)) + 0.4 * (art?.palette ?? 0)
    }
}
