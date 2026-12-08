//
//  StickyMusicBar.swift
//  Weatherific
//
//  Created by Claude on 2025-10-24.
//

import SwiftUI

/// Sticky music bar that stays at the bottom of the screen
/// Shows current track with album art, name, artist, and play button
struct StickyMusicBar: View {
    let viewModel: MusicRecommendationViewModel
    let weather: HourlyWeatherPoint

    init(weather: HourlyWeatherPoint, viewModel: MusicRecommendationViewModel) {
        self.weather = weather
        self.viewModel = viewModel
    }

    var body: some View {
        Group {
            if let track = viewModel.tracks.first {
                HStack(spacing: 12) {
                    // Album art thumbnail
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
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.name)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text(track.artistNames)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }

                    Spacer()

                    HStack(spacing: 12) {
                        // Play/Pause button
                        if track.previewUrl != nil {
                            Button {
                                viewModel.togglePlayPause(for: track)
                            } label: {
                                Image(systemName: viewModel.audioPlayer.isTrackPlaying(track.id) ? "pause.fill" : "play.fill")
                                    .font(.title2)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }

                        // Open in Spotify button
                        Button {
                            viewModel.openTrack(track)
                        } label: {
                            Image(systemName: "arrow.up.right.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        .buttonStyle(.plain)

                        // Refresh button
                        Button {
                            Task {
                                await viewModel.refresh(weather: weather)
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            } else if viewModel.isLoading {
                HStack {
                    ProgressView()
                        .tint(.white)
                    Text("Loading music...")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
            } else {
                Text("No music available")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        // The glass pill only frames a song; loading and empty states sit bare on the cover.
        .background(.ultraThinMaterial.opacity(viewModel.tracks.isEmpty ? 0 : 1))
        .clipShape(RoundedRectangle(cornerRadius: 35))
        .shadow(color: .black.opacity(viewModel.tracks.isEmpty ? 0 : 0.3), radius: 10, y: 5)
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .task {
            await fetchTrack()
        }
        .task(id: Calendar.current.component(.hour, from: Date())) {
            // Refresh when hour changes
            await fetchTrack()
        }
    }

    private func fetchTrack() async {
        await viewModel.fetchRecommendations(weather: weather)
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

#Preview {
    let mockWeather = HourlyWeatherPoint.sample(wmoCode: 0, temperature: 20)

    ZStack {
        Color.blue.ignoresSafeArea()

        VStack {
            Spacer()

            StickyMusicBar(
                weather: mockWeather,
                viewModel: MusicRecommendationViewModel(spotifyService: MockSpotifyService())
            )
            .frame(height: 70)
        }
    }
}
