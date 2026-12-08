//
//  SpotifyAuth.swift
//  Weatherific
//
//  "Connect Spotify": Authorization Code + PKCE sign-in (no client secret in the flow).
//  The refresh token lives in the Keychain, so the app stays signed in across launches
//  and reinstalls of the same build. The web login shares Safari's cookies, so after the
//  first sign-in Spotify usually skips straight to "Agree".
//
//  One-time setup in the Spotify dashboard (developer.spotify.com/dashboard → app → Settings):
//    Redirect URIs: add  weatherific://spotify-callback
//    User Management (Development Mode apps only): add each tester's Spotify email.
//

import AuthenticationServices
import CryptoKit
import Foundation
import Observation
import OSLog
import Security
import UIKit

@Observable
final class SpotifyAuth {
    static let shared = SpotifyAuth()

    struct Profile: Equatable, Sendable {
        let id: String
        let displayName: String
        let imageURL: URL?
    }

    private(set) var profile: Profile?
    private(set) var isSigningIn = false
    private(set) var errorMessage: String?

    var isSignedIn: Bool { refreshToken != nil }

    static let redirectURI = "weatherific://spotify-callback"
    private static let callbackScheme = "weatherific"
    private static let scopes = [
        "user-read-private",          // profile name and picture
        "user-top-read",              // top artists & tracks → taste
        "user-read-recently-played",  // what they've been into lately
        "user-library-read"           // liked songs
    ]

    private var refreshToken: String? {
        didSet { Keychain.set(refreshToken, for: "spotify.refreshToken") }
    }
    private var accessToken: (value: String, expires: Date)?
    private var refreshTask: Task<String, Error>?
    private var webSession: ASWebAuthenticationSession?
    private let contextProvider = PresentationContextProvider()

    private init() {
        refreshToken = Keychain.get("spotify.refreshToken")
        if isSignedIn {
            Task { await loadProfile() }
        }
    }

    // MARK: - Sign in / out

    func signIn() async {
        guard !isSigningIn else { return }
        isSigningIn = true
        errorMessage = nil
        defer { isSigningIn = false }

        let verifier = Self.randomURLSafeString(length: 64)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded()
        let state = Self.randomURLSafeString(length: 16)

        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: SpotifyConfig.clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "scope", value: Self.scopes.joined(separator: " "))
        ]

        do {
            let callback = try await authenticate(url: components.url!)
            let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let error = items.first(where: { $0.name == "error" })?.value {
                errorMessage = error == "access_denied" ? nil : "Spotify said: \(error)"
                return
            }
            guard items.first(where: { $0.name == "state" })?.value == state,
                  let code = items.first(where: { $0.name == "code" })?.value else {
                errorMessage = "Spotify sign-in didn't complete. Try again."
                return
            }
            try await exchange(code: code, verifier: verifier)
            await loadProfile()
            AppLogger.music.info("Spotify connected as \(self.profile?.displayName ?? "?", privacy: .public)")
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            // User closed the sheet; not an error.
        } catch {
            errorMessage = error.localizedDescription
            AppLogger.music.error("Spotify sign-in failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func signOut() {
        refreshToken = nil
        accessToken = nil
        profile = nil
        errorMessage = nil
    }

    // MARK: - Tokens

    /// A valid user access token, refreshing it if needed. Nil when signed out.
    func validAccessToken() async throws -> String? {
        guard isSignedIn else { return nil }
        if let accessToken, accessToken.expires > Date().addingTimeInterval(60) {
            return accessToken.value
        }
        if let refreshTask { return try await refreshTask.value }
        let task = Task { try await refreshAccessToken() }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    /// Called when Spotify rejects the current token.
    func invalidateAccessToken() {
        accessToken = nil
    }

    private func exchange(code: String, verifier: String) async throws {
        try await tokenRequest([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "client_id": SpotifyConfig.clientID,
            "code_verifier": verifier
        ])
    }

    private func refreshAccessToken() async throws -> String {
        guard let refreshToken else { throw SpotifyError.notConfigured }
        try await tokenRequest([
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": SpotifyConfig.clientID
        ])
        guard let accessToken else { throw SpotifyError.authenticationFailed(0) }
        return accessToken.value
    }

    private func tokenRequest(_ form: [String: String]) async throws {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(form.formURLEncoded.utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            // 400 invalid_grant on refresh = the user revoked access; forget them.
            if status == 400, form["grant_type"] == "refresh_token" { signOut() }
            throw SpotifyError.authenticationFailed(status)
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let body = try decoder.decode(UserTokenResponse.self, from: data)
        accessToken = (body.accessToken, Date().addingTimeInterval(TimeInterval(body.expiresIn)))
        // Spotify may rotate the refresh token; keep the newest.
        if let newRefresh = body.refreshToken { refreshToken = newRefresh }
    }

    private struct UserTokenResponse: Decodable {
        let accessToken: String
        let expiresIn: Int
        let refreshToken: String?
    }

    // MARK: - Profile

    private func loadProfile() async {
        struct Me: Decodable {
            let id: String
            let displayName: String?
            let images: [SpotifyImage]?
        }
        do {
            guard let token = try await validAccessToken() else { return }
            var request = URLRequest(url: URL(string: "https://api.spotify.com/v1/me")!)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                // 403 here almost always means the account isn't on the app's User Management list.
                if (response as? HTTPURLResponse)?.statusCode == 403 {
                    errorMessage = "This Spotify account isn't allowed to use the app yet. Add it under User Management in the Spotify dashboard."
                }
                return
            }
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            let me = try decoder.decode(Me.self, from: data)
            profile = Profile(id: me.id, displayName: me.displayName ?? me.id, imageURL: me.images?.first?.url)
        } catch {
            AppLogger.music.error("Spotify profile failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Web session

    private func authenticate(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callback: .customScheme(Self.callbackScheme)) { callback, error in
                if let callback {
                    continuation.resume(returning: callback)
                } else {
                    continuation.resume(throwing: error ?? SpotifyError.authenticationFailed(0))
                }
            }
            // Share Safari's Spotify login so returning testers don't retype a password.
            session.prefersEphemeralWebBrowserSession = false
            session.presentationContextProvider = contextProvider
            webSession = session
            session.start()
        }
    }

    private static func randomURLSafeString(length: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: length)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncoded()
    }
}

private final class PresentationContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) { return window }
        return ASPresentationAnchor(windowScene: scenes.first!)
    }
}

// MARK: - Helpers

private extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

private extension Dictionary where Key == String, Value == String {
    var formURLEncoded: String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0.value)" }
            .joined(separator: "&")
    }
}

/// Minimal Keychain wrapper for one string per key.
enum Keychain {
    private static let service = "solid.house.Weatherific"

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ value: String?, for key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        guard let value else { return }
        var attributes = query
        attributes[kSecValueData as String] = Data(value.utf8)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attributes as CFDictionary, nil)
    }
}
