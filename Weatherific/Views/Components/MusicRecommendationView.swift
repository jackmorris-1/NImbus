//
//  MusicRecommendationView.swift
//  Weatherific
//
//  Created by Claude on 2025-10-24.
//

import SwiftUI

// MARK: - Main Music Recommendation View

struct MusicRecommendationView: View {
    let weather: HourlyWeatherPoint
    let viewModel: MusicRecommendationViewModel

    var body: some View {
        VStack(spacing: 12) {
            // Keep the current songs on screen while a refresh loads.
            if !viewModel.tracks.isEmpty {
                trackListView
                    .opacity(viewModel.isLoading ? 0.5 : 1)
                    .animation(.easeOut(duration: 0.2), value: viewModel.isLoading)
            } else if viewModel.isLoading {
                loadingView
            } else if let error = viewModel.errorMessage {
                errorView(error: error)
            } else {
                emptyStateView
            }

            SpotifyAccountView(weather: weather, viewModel: viewModel)
                .padding(.top, 20)
        }
        .padding(.horizontal, 20)
        .task(id: weather.id) {
            await viewModel.fetchRecommendations(weather: weather)
        }
    }

    // MARK: - Subviews

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.white)
            Text("Finding the perfect songs...")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private func errorView(error: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.system(size: 32))
                .foregroundStyle(.white.opacity(0.6))

            Text(viewModel.displayError)
                .font(.subheadline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button {
                Task { await viewModel.reload(weather: weather) }
            } label: {
                Label("Try again", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.15), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.system(size: 40))
                .foregroundStyle(.white.opacity(0.6))

            Text("No recommendations available")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private var trackListView: some View {
        VStack(spacing: 8) {
            ForEach(viewModel.tracks.prefix(5)) { track in
                TrackRowView(
                    track: track,
                    audioPlayer: viewModel.audioPlayer,
                    onPlayPause: {
                        viewModel.togglePlayPause(for: track)
                    },
                    onOpenSpotify: {
                        viewModel.openTrack(track)
                    }
                )
            }
        }
    }
}

// MARK: - Track Row View

struct TrackRowView: View {
    let track: SpotifyTrack
    let audioPlayer: AudioPlayerService
    let onPlayPause: () -> Void
    let onOpenSpotify: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Album art
            if let imageURL = track.album.thumbnailURL {
                ArtworkImage(url: imageURL) {
                    albumArtPlaceholder
                }
                .frame(width: 50, height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                albumArtPlaceholder
                    .frame(width: 50, height: 50)
            }

            // Track info
            VStack(alignment: .leading, spacing: 4) {
                Text(track.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(track.artistNames)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(track.formattedDuration)
                        .font(.caption2)

                    if track.explicit {
                        Text("E")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(.red.opacity(0.8))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
                .foregroundStyle(.white.opacity(0.6))

                // Progress bar (only show when this track is playing)
                if audioPlayer.isCurrentTrack(track.id) {
                    ProgressView(value: audioPlayer.currentProgress)
                        .tint(.white)
                        .frame(height: 2)
                }
            }

            Spacer()

            // Action buttons
            HStack(spacing: 12) {
                // Play/Pause button (only show if preview URL exists)
                if track.previewUrl != nil {
                    Button(action: onPlayPause) {
                        Image(systemName: audioPlayer.isTrackPlaying(track.id) ? "pause.circle.fill" : "play.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }

                // Open in Spotify button
                Button(action: onOpenSpotify) {
                    Image(systemName: "arrow.up.right.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(.white.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var albumArtPlaceholder: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(.white.opacity(0.1))
            .overlay {
                Image(systemName: "music.note")
                    .foregroundStyle(.white.opacity(0.5))
            }
    }
}

// MARK: - Compact Music Button (for non-expanded state in main view)

struct CompactMusicButton: View {
    let weatherCode: Int
    let temperature: Double
    let time: Date
    @Binding var isExpanded: Bool

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
        }) {
            HStack(spacing: 12) {
                Image(systemName: "music.note.list")
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Music Recommendations")
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    Text("Based on current weather")
                        .font(.caption)
                        .opacity(0.8)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .opacity(0.6)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .foregroundStyle(.white)
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        Color.blue.ignoresSafeArea()

        let mockWeather = HourlyWeatherPoint.sample(wmoCode: 0, temperature: 22)

        VStack {
            Spacer()

            MusicRecommendationView(
                weather: mockWeather,
                viewModel: MusicRecommendationViewModel(spotifyService: MockSpotifyService())
            )
            .padding()

            Spacer()
        }
    }
}
