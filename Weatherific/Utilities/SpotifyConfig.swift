//
//  SpotifyConfig.swift
//  Weatherific
//

import Foundation

/// Spotify app credentials (Client Credentials flow).
/// Keys live in Secrets.swift (gitignored). Copy Secrets.swift.example to set them up.
nonisolated enum SpotifyConfig {
    static let clientID = Secrets.spotifyClientID
    static let clientSecret = Secrets.spotifyClientSecret

    static var hasValidCredentials: Bool {
        !clientID.isEmpty && !clientSecret.isEmpty && !clientID.contains("YOUR_")
    }
}
