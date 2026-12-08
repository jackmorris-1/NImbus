//
//  SpotifySetupView.swift
//  Weatherific
//
//  Spotify sign-in, styled like Sign in with Apple: one full-width, high-contrast
//  capsule with the logo and "Continue with Spotify", one quiet line under it, no card.
//  Once signed in it collapses to a small "Tuned to <name>" row.
//

import SwiftUI

struct SpotifyAccountView: View {
    let weather: HourlyWeatherPoint
    let viewModel: MusicRecommendationViewModel
    private let auth = SpotifyAuth.shared

    var body: some View {
        VStack(spacing: 10) {
            if let profile = auth.profile {
                signedIn(profile)
            } else {
                ContinueWithSpotifyButton(isWorking: auth.isSigningIn || auth.isSignedIn) {
                    Task { await auth.signIn() }
                }
                Text(auth.errorMessage ?? "Mix in songs you already love.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(auth.errorMessage == nil ? 0.55 : 0.85))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: auth.isSignedIn) { _, _ in
            Task { await viewModel.reload(weather: weather) }
        }
        .animation(.easeOut(duration: 0.25), value: auth.profile)
    }

    private func signedIn(_ profile: SpotifyAuth.Profile) -> some View {
        HStack(spacing: 10) {
            ArtworkImage(url: profile.imageURL) {
                SpotifyGlyph().padding(5)
            }
            .frame(width: 28, height: 28)
            .clipShape(Circle())

            Text("Tuned to \(profile.displayName)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)

            Spacer(minLength: 8)

            Button("Sign out") { auth.signOut() }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white.opacity(0.55))
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }
}

/// The "Continue with Spotify" capsule. White on the app's dark, image-led backgrounds,
/// the way Sign in with Apple's white style sits on dark screens.
struct ContinueWithSpotifyButton: View {
    var isWorking = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Group {
                    if isWorking {
                        ProgressView().tint(.black)
                    } else {
                        SpotifyGlyph()
                    }
                }
                .frame(width: 22, height: 22)

                Text("Continue with Spotify")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(.white, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(isWorking)
        .accessibilityLabel("Continue with Spotify")
    }
}

/// Spotify's mark: a green disc with three arcs.
struct SpotifyGlyph: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(Color(red: 0.12, green: 0.84, blue: 0.38))
                ForEach(0..<3, id: \.self) { i in
                    let widths: [CGFloat] = [0.62, 0.5, 0.38]
                    let ys: [CGFloat] = [0.36, 0.52, 0.66]
                    let lines: [CGFloat] = [0.1, 0.085, 0.07]
                    Arc()
                        .stroke(.black, style: StrokeStyle(lineWidth: s * lines[i], lineCap: .round))
                        .frame(width: s * widths[i], height: s * widths[i] * 0.32)
                        .position(x: s / 2, y: s * ys[i])
                }
            }
            .frame(width: s, height: s)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private struct Arc: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.4))
            return path
        }
    }
}

/// Subtle press feedback (scale + dim), like system buttons.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

#Preview {
    ZStack {
        Color(red: 0.2, green: 0.2, blue: 0.3).ignoresSafeArea()
        VStack(spacing: 10) {
            ContinueWithSpotifyButton {}
            Text("Mix in songs you already love.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(20)
    }
}
