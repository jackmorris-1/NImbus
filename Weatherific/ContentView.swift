//
//  ContentView.swift
//  Weatherific
//
//  Created by Russ Matsuo on 10/14/25.
//

import SwiftUI
import CoreLocation

// MARK: - Content View
struct ContentView: View {
    @State private var locationManager = LocationManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if let location = locationManager.currentLocation {
                MainWeatherView(
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude,
                    placeName: locationManager.placeName
                )
                .onAppear {
                    AppLogger.stateTransition(
                        category: AppLogger.ui,
                        from: "LocationFlow",
                        to: "MainWeatherView",
                        context: "Location obtained"
                    )
                }
            } else if locationManager.isLoading {
                LocationLoadingView()
                    .onAppear {
                        AppLogger.stateTransition(
                            category: AppLogger.ui,
                            from: "Initial",
                            to: "LocationLoadingView",
                            context: "Fetching location"
                        )
                    }
            } else if let error = locationManager.errorMessage {
                LocationErrorView(error: error) {
                    locationManager.requestLocation()
                }
                .onAppear {
                    AppLogger.stateTransition(
                        category: AppLogger.ui,
                        from: "LocationFlow",
                        to: "LocationErrorView",
                        context: error
                    )
                }
            } else {
                LocationPermissionView {
                    locationManager.requestLocation()
                }
                .onAppear {
                    AppLogger.stateTransition(
                        category: AppLogger.ui,
                        from: "Initial",
                        to: "LocationPermissionView",
                        context: "Requesting permission"
                    )
                }
            }
        }
        .onAppear {
            AppLogger.journeyStart(.appLaunch)
            locationManager.requestLocation()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { locationManager.refreshIfStale() }
        }
    }
}

// MARK: - Location Loading View
struct LocationLoadingView: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color.blue.gradient)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(.white)

                Text("Finding your location...")
                    .font(.headline)
                    .foregroundStyle(.white)
            }
        }
    }
}

// MARK: - Location Error View
struct LocationErrorView: View {
    let error: String
    let retryAction: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color.blue.gradient)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "location.slash.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.white)

                Text("Location Error")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)

                Text(error)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 40)

                Button(action: retryAction) {
                    Label("Try Again", systemImage: "arrow.clockwise")
                        .font(.headline)
                        .padding(.horizontal, 30)
                        .padding(.vertical, 15)
                        .background(Color.white)
                        .foregroundStyle(.blue)
                        .cornerRadius(10)
                }
            }
        }
    }
}

// MARK: - Location Permission View
struct LocationPermissionView: View {
    let requestAction: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color.blue.gradient)
                .ignoresSafeArea()

            VStack(spacing: 30) {
                Image(systemName: "location.circle.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.white)

                VStack(spacing: 12) {
                    Text("Location Access")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)

                    Text("Weatherific needs your location to provide accurate weather forecasts")
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 40)
                }

                Button(action: requestAction) {
                    Label("Enable Location", systemImage: "location.fill")
                        .font(.headline)
                        .padding(.horizontal, 30)
                        .padding(.vertical, 15)
                        .background(Color.white)
                        .foregroundStyle(.blue)
                        .cornerRadius(10)
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
