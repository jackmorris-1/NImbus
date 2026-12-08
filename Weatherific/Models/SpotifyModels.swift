//
//  SpotifyModels.swift
//  Weatherific
//
//  Decoded with `.convertFromSnakeCase`.
//

import Foundation

nonisolated struct SpotifyTrack: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let uri: String
    let previewUrl: String?   // Spotify no longer returns previews for new apps; usually nil
    let popularity: Int?      // 0–100; Spotify is removing this for some apps, so treat nil as unknown
    let durationMs: Int
    let explicit: Bool
    let artists: [SpotifyArtist]
    let album: SpotifyAlbum

    var artistNames: String {
        artists.map(\.name).joined(separator: ", ")
    }

    var formattedDuration: String {
        let seconds = durationMs / 1000
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    var webURL: URL? {
        URL(string: "https://open.spotify.com/track/\(id)")
    }
}

nonisolated struct SpotifyArtist: Decodable, Hashable, Sendable {
    let id: String?
    let name: String
}

nonisolated struct SpotifyAlbum: Decodable, Hashable, Sendable {
    let id: String?
    let name: String
    let images: [SpotifyImage]   // Spotify orders these largest first (640, 300, 64)

    /// Full-screen background art.
    var bestImageURL: URL? { images.first?.url }
    /// ~300px: crisp in list rows and the music bar on 3x screens.
    var thumbnailURL: URL? { images.dropFirst().first?.url ?? images.first?.url }
    /// Smallest image, used only for analysing the art's colors.
    var analysisImageURL: URL? { images.last?.url }
}

nonisolated struct SpotifyImage: Decodable, Hashable, Sendable {
    let url: URL
    let width: Int?
}

nonisolated struct SpotifyPlaylist: Decodable, Sendable {
    let id: String
    let name: String
    let description: String?
    let trackCount: Int

    private enum CodingKeys: String, CodingKey { case id, name, description, tracks, items }
    private struct Count: Decodable { let total: Int }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        // Spotify has been renaming `tracks` → `items` on playlist objects; accept either.
        let count = try c.decodeIfPresent(Count.self, forKey: .tracks) ?? c.decodeIfPresent(Count.self, forKey: .items)
        trackCount = count?.total ?? 0
    }

    init(id: String, name: String, description: String? = nil, trackCount: Int) {
        self.id = id
        self.name = name
        self.description = description
        self.trackCount = trackCount
    }
}

// MARK: - Response envelopes

nonisolated struct SpotifyTokenResponse: Decodable {
    let accessToken: String
    let expiresIn: Int
}

nonisolated struct SpotifyPlaylistSearchResponse: Decodable {
    struct Page: Decodable { let items: [SpotifyPlaylist?] }   // Spotify returns nulls for removed playlists
    let playlists: Page
}

nonisolated struct SpotifyTrackSearchResponse: Decodable {
    struct Page: Decodable { let items: [SpotifyTrack] }
    let tracks: Page
}

nonisolated struct SpotifyPlaylistItemsResponse: Decodable {
    struct Item: Decodable {
        let track: SpotifyTrack?

        private enum CodingKeys: String, CodingKey { case track, item, isLocal }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            // Local files, podcast episodes and removed tracks don't decode as tracks; skip them.
            // Spotify is renaming `track` → `item` here; accept either.
            let isLocal = (try? c.decode(Bool.self, forKey: .isLocal)) ?? false
            track = isLocal ? nil : (try? c.decode(SpotifyTrack.self, forKey: .item)) ?? (try? c.decode(SpotifyTrack.self, forKey: .track))
        }
    }
    let items: [Item]
}
