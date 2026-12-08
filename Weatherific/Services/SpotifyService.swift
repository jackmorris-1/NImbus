//
//  SpotifyService.swift
//  Weatherific
//
//  Thin Spotify Web API client.
//  - Catalog calls (search, playlist items) use the app token (Client Credentials), so
//    music works before anyone signs in.
//  - "Me" calls (top tracks, recently played, liked songs) use the signed-in user's token
//    from SpotifyAuth, and return [] when nobody is signed in.
//  /recommendations, /audio-features and artist genres are gone for new apps, so taste and
//  mood are inferred from playlists, listening history and album art instead.
//

import Foundation

protocol SpotifyServiceProtocol: Sendable {
    func searchPlaylists(_ query: String, limit: Int) async throws -> [SpotifyPlaylist]
    func playlistTracks(_ playlistID: String, limit: Int, offset: Int) async throws -> [SpotifyTrack]
    func searchTracks(_ query: String, limit: Int) async throws -> [SpotifyTrack]
    /// The signed-in user's listening (top, recent, liked). Empty when signed out.
    func userTaste() async -> SpotifyTaste
}

/// What the signed-in listener actually plays.
nonisolated struct SpotifyTaste: Sendable {
    var tracks: [SpotifyTrack] = []
    /// Artist ID → weight (higher = listened to more).
    var artistWeights: [String: Double] = [:]

    static let empty = SpotifyTaste()
    var isEmpty: Bool { tracks.isEmpty && artistWeights.isEmpty }
}

enum SpotifyError: LocalizedError {
    case notConfigured
    case authenticationFailed(Int)
    case rateLimited
    case apiError(Int)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Spotify credentials not configured. Add them to SpotifyConfig.swift."
        case .authenticationFailed(let code): return "Couldn't sign in to Spotify (status \(code))."
        case .rateLimited: return "Spotify is busy right now. Try again in a minute."
        case .apiError(let code): return "Spotify returned an error (status \(code))."
        }
    }
}

final class SpotifyService: SpotifyServiceProtocol {
    private let session: URLSession
    private let tokens: SpotifyTokenStore
    private let auth: SpotifyAuth
    /// Market for track availability: the device's region, defaulting to US.
    private let market = Locale.current.region?.identifier ?? "US"
    /// Spotify caps search pages at 10 for many apps; stay within it everywhere.
    private let maxSearchPage = 10

    private var tasteCache: (taste: SpotifyTaste, userID: String?, fetched: Date)?

    init(session: URLSession = .shared, auth: SpotifyAuth = .shared) {
        self.session = session
        self.tokens = SpotifyTokenStore(session: session)
        self.auth = auth
    }

    func searchPlaylists(_ query: String, limit: Int) async throws -> [SpotifyPlaylist] {
        let response: SpotifyPlaylistSearchResponse = try await get("search", [
            "q": query, "type": "playlist", "limit": String(min(limit, maxSearchPage))
        ])
        return response.playlists.items.compactMap { $0 }
    }

    func playlistTracks(_ playlistID: String, limit: Int, offset: Int) async throws -> [SpotifyTrack] {
        let response: SpotifyPlaylistItemsResponse = try await get("playlists/\(playlistID)/items", [
            "limit": String(limit),
            "offset": String(offset),
            "fields": "items(is_local,track(\(Self.trackFields)),item(\(Self.trackFields)))"
        ])
        return response.items.compactMap(\.track)
    }

    func searchTracks(_ query: String, limit: Int) async throws -> [SpotifyTrack] {
        // Page through in chunks of 10 to respect the search cap.
        var results: [SpotifyTrack] = []
        var offset = 0
        while results.count < limit {
            let response: SpotifyTrackSearchResponse = try await get("search", [
                "q": query, "type": "track",
                "limit": String(min(maxSearchPage, limit - results.count)),
                "offset": String(offset)
            ])
            results += response.tracks.items
            offset += maxSearchPage
            if response.tracks.items.count < maxSearchPage { break }
        }
        return results
    }

    func userTaste() async -> SpotifyTaste {
        guard auth.isSignedIn else { return .empty }
        if let tasteCache, tasteCache.userID == auth.profile?.id,
           Date().timeIntervalSince(tasteCache.fetched) < 30 * 60 {
            return tasteCache.taste
        }

        async let shortTop: Page<SpotifyTrack>? = try? userGet("me/top/tracks", ["limit": "50", "time_range": "short_term"])
        async let mediumTop: Page<SpotifyTrack>? = try? userGet("me/top/tracks", ["limit": "50", "time_range": "medium_term"])
        async let artists: Page<SpotifyArtist>? = try? userGet("me/top/artists", ["limit": "50", "time_range": "medium_term"])
        async let recent: Page<Played>? = try? userGet("me/player/recently-played", ["limit": "50"])
        async let liked: Page<Saved>? = try? userGet("me/tracks", ["limit": "50"])

        let (short, medium, topArtists, played, saved) = await (shortTop, mediumTop, artists, recent, liked)

        var taste = SpotifyTaste()
        var seen = Set<String>()
        let allTracks = (short?.items ?? []) + (medium?.items ?? [])
            + (played?.items.compactMap(\.track) ?? []) + (saved?.items.compactMap(\.track) ?? [])
        for track in allTracks where seen.insert(track.id).inserted {
            taste.tracks.append(track)
        }

        // Top artists rank highest; artists that keep showing up in their tracks count too.
        for (rank, artist) in (topArtists?.items ?? []).enumerated() {
            guard let id = artist.id else { continue }
            taste.artistWeights[id, default: 0] += 1.0 - Double(rank) / 60
        }
        for track in allTracks {
            for artist in track.artists { if let id = artist.id { taste.artistWeights[id, default: 0] += 0.15 } }
        }

        tasteCache = (taste, auth.profile?.id, Date())
        return taste
    }

    // MARK: - Request plumbing

    private static let trackFields = "id,name,uri,preview_url,popularity,duration_ms,explicit,artists(id,name),album(id,name,images(url,width))"

    private func get<T: Decodable>(_ path: String, _ query: [String: String], retryOnAuthFailure: Bool = true) async throws -> T {
        let token = try await tokens.token()
        do {
            return try await request(path, query, token: token)
        } catch SpotifyError.authenticationFailed(401) where retryOnAuthFailure {
            await tokens.invalidate()
            return try await get(path, query, retryOnAuthFailure: false)
        }
    }

    private func userGet<T: Decodable>(_ path: String, _ query: [String: String], retryOnAuthFailure: Bool = true) async throws -> T {
        guard let token = try await auth.validAccessToken() else { throw SpotifyError.notConfigured }
        do {
            return try await request(path, query, token: token)
        } catch SpotifyError.authenticationFailed(401) where retryOnAuthFailure {
            auth.invalidateAccessToken()
            return try await userGet(path, query, retryOnAuthFailure: false)
        }
    }

    private func request<T: Decodable>(_ path: String, _ query: [String: String], token: String) async throws -> T {
        var components = URLComponents(string: "https://api.spotify.com/v1/\(path)")
        components?.queryItems = (query.merging(["market": market]) { current, _ in current })
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components?.url else { throw NetworkError.badURL }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10   // a stuck call shouldn't hold the whole screen
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        switch status {
        case 200..<300:
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode(T.self, from: data)
        case 401:
            throw SpotifyError.authenticationFailed(401)
        case 429:
            throw SpotifyError.rateLimited
        default:
            throw SpotifyError.apiError(status)
        }
    }
}

private nonisolated struct Page<T: Decodable>: Decodable { let items: [T] }
private nonisolated struct Played: Decodable { let track: SpotifyTrack? }
private nonisolated struct Saved: Decodable { let track: SpotifyTrack? }

/// Caches the app access token and makes sure concurrent callers share one refresh.
actor SpotifyTokenStore {
    private let session: URLSession
    private var cached: (token: String, expires: Date)?
    private var inFlight: Task<String, Error>?

    init(session: URLSession) {
        self.session = session
    }

    func token() async throws -> String {
        if let cached, cached.expires > Date().addingTimeInterval(60) {
            return cached.token
        }
        if let inFlight {
            return try await inFlight.value
        }
        let task = Task { try await requestToken() }
        inFlight = task
        defer { inFlight = nil }
        return try await task.value
    }

    func invalidate() {
        cached = nil
    }

    private func requestToken() async throws -> String {
        guard SpotifyConfig.hasValidCredentials else { throw SpotifyError.notConfigured }

        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        let credentials = Data("\(SpotifyConfig.clientID):\(SpotifyConfig.clientSecret)".utf8).base64EncodedString()
        request.setValue("Basic \(credentials)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("grant_type=client_credentials".utf8)

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw SpotifyError.authenticationFailed(status) }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let body = try decoder.decode(SpotifyTokenResponse.self, from: data)
        cached = (body.accessToken, Date().addingTimeInterval(TimeInterval(body.expiresIn)))
        return body.accessToken
    }
}

// MARK: - Preview mock

final class MockSpotifyService: SpotifyServiceProtocol {
    private static let tracks: [SpotifyTrack] = [
        SpotifyTrack(
            id: "mock1", name: "Sunny Day Vibes", uri: "spotify:track:mock1", previewUrl: nil,
            popularity: 85, durationMs: 215_000, explicit: false,
            artists: [SpotifyArtist(id: "artist1", name: "The Weather Band")],
            album: SpotifyAlbum(id: "album1", name: "Climate Classics", images: [])
        ),
        SpotifyTrack(
            id: "mock2", name: "Rainy Mood", uri: "spotify:track:mock2", previewUrl: nil,
            popularity: 72, durationMs: 198_000, explicit: false,
            artists: [SpotifyArtist(id: "artist2", name: "Storm Sounds")],
            album: SpotifyAlbum(id: "album2", name: "Precipitation Playlist", images: [])
        )
    ]

    func searchPlaylists(_ query: String, limit: Int) async throws -> [SpotifyPlaylist] {
        [SpotifyPlaylist(id: "mock", name: query, trackCount: Self.tracks.count)]
    }

    func playlistTracks(_ playlistID: String, limit: Int, offset: Int) async throws -> [SpotifyTrack] {
        Self.tracks
    }

    func searchTracks(_ query: String, limit: Int) async throws -> [SpotifyTrack] {
        Self.tracks
    }

    func userTaste() async -> SpotifyTaste { .empty }
}
