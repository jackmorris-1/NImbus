//
//  CompactMusicWidget.swift
//  Weatherific
//
//  Created by Claude on 2025-10-24.
//

import SwiftUI
import Combine

/// Compact music widget that displays behind the temperature
/// Shows album art and track info for a weather-recommended song
struct CompactMusicWidget: View {
    @State private var viewModel: MusicRecommendationViewModel
    let weather: HourlyWeatherPoint

    init(weather: HourlyWeatherPoint, service: SpotifyServiceProtocol = SpotifyService()) {
        self.weather = weather
        self._viewModel = State(initialValue: MusicRecommendationViewModel(spotifyService: service))
    }

    var body: some View {
        Group {
            if let track = viewModel.tracks.first {
                // Show album art with track info
                GeometryReader { geometry in
                    ZStack(alignment: .bottom) {
                        // Album art background
                        if let imageURL = track.album.bestImageURL {
                            AsyncImage(url: imageURL) { phase in
                                switch phase {
                                case .success(let image):
                                    image
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: geometry.size.width, height: geometry.size.height)
                                        .clipped()
                                        .blur(radius: 40)
                                        .overlay(
                                            LinearGradient(
                                                colors: [
                                                    .black.opacity(0.3),
                                                    .black.opacity(0.6)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                default:
                                    defaultBackground
                                }
                            }
                        } else {
                            defaultBackground
                        }

                        // Track info overlay at bottom
                        VStack(spacing: 4) {
                            HStack(spacing: 8) {
                                // Small album art thumbnail
                                if let imageURL = track.album.thumbnailURL {
                                    AsyncImage(url: imageURL) { image in
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                    } placeholder: {
                                        albumPlaceholder
                                    }
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                } else {
                                    albumPlaceholder
                                        .frame(width: 40, height: 40)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.name)
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.white)
                                        .lineLimit(1)

                                    Text(track.artistNames)
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.8))
                                        .lineLimit(1)
                                }

                                Spacer()

                                Image(systemName: "music.note")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            .padding(12)
                            .background(.ultraThinMaterial.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .padding(16)
                    }
                }
            } else if viewModel.isLoading {
                // Loading state
                loadingView
            } else {
                // No track available - show subtle pattern
                defaultBackground
            }
        }
        .task {
            guard SpotifyConfig.hasValidCredentials else { return }
            await viewModel.fetchRecommendations(weather: weather)
        }
    }

    // MARK: - Subviews

    private var defaultBackground: some View {
        LinearGradient(
            colors: [
                Color.blue.opacity(0.3),
                Color.purple.opacity(0.2)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var loadingView: some View {
        ZStack {
            defaultBackground

            ProgressView()
                .tint(.white.opacity(0.5))
        }
    }

    private var albumPlaceholder: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(.white.opacity(0.1))
            .overlay {
                Image(systemName: "music.note")
                    .foregroundStyle(.white.opacity(0.5))
                    .font(.caption)
            }
    }
}

/// Minimal version - shows album art with subtle track info and play button
/// Refreshes every hour
struct MinimalMusicWidget: View {
    let viewModel: MusicRecommendationViewModel
    @State private var currentHour: Int = Calendar.current.component(.hour, from: Date())
    let weather: HourlyWeatherPoint

    init(weather: HourlyWeatherPoint, viewModel: MusicRecommendationViewModel) {
        self.weather = weather
        self.viewModel = viewModel
    }

    var body: some View {
        GeometryReader { geometry in
            Group {
                if let track = viewModel.tracks.first, let imageURL = track.album.bestImageURL {
                    // Full-screen album art. A song change blurs the current cover, blends
                    // its colours into the next one while blurred, then un-blurs to reveal it.
                    AlbumBackdrop(url: imageURL, size: geometry.size)
                        .overlay(
                            LinearGradient(
                                colors: [
                                    .black.opacity(0.25),
                                    .black.opacity(0.15),
                                    .black.opacity(0.05)
                                ],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        // Bright covers get dimmed just enough for the white temperature.
                        .overlay(Color.black.opacity(viewModel.heroDim))
                        .animation(.easeInOut(duration: 1.2), value: viewModel.heroDim)
                } else {
                    Color.clear
                }
            }
        }
        .task {
            await fetchTrack()
        }
        .task(id: currentHour) {
            // Refresh when hour changes
            await fetchTrack()
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            // Check if hour has changed every minute
            let newHour = Calendar.current.component(.hour, from: Date())
            if newHour != currentHour {
                currentHour = newHour
            }
        }
    }

    private func fetchTrack() async {
        await viewModel.fetchRecommendations(weather: weather)
    }
}

#Preview("Compact Widget") {
    let mockWeather = HourlyWeatherPoint.sample(wmoCode: 0, temperature: 20)

    ZStack {
        Color.blue.ignoresSafeArea()

        CompactMusicWidget(
            weather: mockWeather,
            service: MockSpotifyService()
        )
        .frame(height: 300)
        .padding()
    }
}

#Preview("Minimal Widget") {
    let mockWeather = HourlyWeatherPoint.sample(wmoCode: 0, temperature: 20)

    ZStack {
        MinimalMusicWidget(
            weather: mockWeather,
            viewModel: MusicRecommendationViewModel(spotifyService: MockSpotifyService())
        )
        .ignoresSafeArea()

        VStack {
            Text("58°")
                .font(.system(size: 120, weight: .thin))
                .foregroundStyle(.white)
        }
    }
}

/// The full-screen cover behind the temperature, with a three-beat song change:
/// blur the current cover → blend its colours into the next (still blurred) → un-blur.
/// The next cover loads while the first beat plays, so there is no empty frame between songs.
struct AlbumBackdrop: View {
    let url: URL
    let size: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var shown: UIImage?
    @State private var incoming: UIImage?
    @State private var incomingOpacity: Double = 0
    @State private var blur: CGFloat = 0

    private let maxBlur: CGFloat = 48
    private let blurIn = 0.45      // beat 1: soften the current cover
    private let blend = 0.7        // beat 2: colours cross while blurred
    private let reveal = 0.8       // beat 3: sharpen into the new cover

    var body: some View {
        ZStack {
            if let shown { cover(shown) }
            if let incoming { cover(incoming).opacity(incomingOpacity) }
        }
        .frame(width: size.width, height: size.height)
        .blur(radius: blur, opaque: true)
        .scaleEffect(1 + blur / maxBlur * 0.06)   // hides the blur's soft edge
        .clipped()
        .task(id: url) { await change(to: url) }
    }

    private func cover(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: size.width, height: size.height)
            .clipped()
    }

    private func resolve(_ cached: UIImage?, _ load: Task<UIImage?, Never>) async -> UIImage? {
        if let cached { return cached }
        return await load.value
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    @MainActor
    private func change(to url: URL) async {
        // A change interrupted mid-blend: settle on whatever was arriving.
        if let incoming { shown = incoming; self.incoming = nil; incomingOpacity = 0 }

        let next = ArtworkCache.shared.cached(url)
        let load = Task { await ArtworkCache.shared.load(url) }

        // First cover: fade up out of a blur.
        guard shown != nil else {
            guard let image = await resolve(next, load) else { return }
            blur = reduceMotion ? 0 : maxBlur
            incoming = image; incomingOpacity = 0
            withAnimation(.easeOut(duration: reduceMotion ? 0.3 : 0.5)) { incomingOpacity = 1 }
            await pause(0.5)
            shown = image; incoming = nil; incomingOpacity = 0
            withAnimation(.easeOut(duration: reduceMotion ? 0 : reveal)) { blur = 0 }
            return
        }

        if reduceMotion {
            guard let image = await resolve(next, load) else { return }
            incoming = image
            withAnimation(.easeInOut(duration: 0.4)) { incomingOpacity = 1 }
            await pause(0.4)
            shown = image; incoming = nil; incomingOpacity = 0
            return
        }

        // Beat 1 — blur the current cover while the next one downloads.
        withAnimation(.easeIn(duration: blurIn)) { blur = maxBlur }
        await pause(blurIn)
        guard let image = await resolve(next, load), !Task.isCancelled else {
            withAnimation(.easeOut(duration: reveal)) { blur = 0 }
            return
        }

        // Beat 2 — blend the colours across, still blurred.
        incoming = image; incomingOpacity = 0
        withAnimation(.easeInOut(duration: blend)) { incomingOpacity = 1 }
        await pause(blend)
        if Task.isCancelled { return }
        shown = image; incoming = nil; incomingOpacity = 0

        // Beat 3 — reveal.
        withAnimation(.easeOut(duration: reveal)) { blur = 0 }
    }
}
