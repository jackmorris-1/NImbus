//
//  MainWeatherView.swift
//  Weatherific
//
//  Created by TDD on 2025-10-14.
//

import SwiftUI
import Combine

struct MainWeatherView: View {
    @State private var viewModel: WeatherViewModel
    @State private var musicViewModel: MusicRecommendationViewModel
    @AccessibilityFocusState private var isHourFocused: Bool
    @State private var scrollOffset: CGFloat = 0
    @State private var scrollPosition = ScrollPosition(y: 0)
    @State private var cachedSunrise: Date? = nil
    @State private var cachedSunset: Date? = nil
    @State private var cachedDate: Date? = nil
    @State private var albumGradientColors: (Color, Color)? = nil
    @Environment(\.scenePhase) private var scenePhase

    let latitude: Double
    let longitude: Double
    var placeName: String? = nil
    private let detailCardPeek: CGFloat = 16
    private let musicBarHeight: CGFloat = 70

    init(latitude: Double, longitude: Double, placeName: String? = nil, service: WeatherServiceProtocol = OpenMeteoService(), spotifyService: SpotifyServiceProtocol = SpotifyService()) {
        self.latitude = latitude
        self.longitude = longitude
        self.placeName = placeName
        self._viewModel = State(initialValue: WeatherViewModel(service: service))
        self._musicViewModel = State(initialValue: MusicRecommendationViewModel(spotifyService: spotifyService))
    }

    var body: some View {
        ZStack {
            // Dynamic background with compositing optimization
            ZStack {
                BackgroundView(weatherCode: viewModel.currentHourData?.wmoCode ?? 0)
                    .ignoresSafeArea()

                // Full-screen album art (if Spotify configured)
                if SpotifyConfig.hasValidCredentials, let currentHour = viewModel.currentHourData {
                    MinimalMusicWidget(
                        weather: currentHour,
                        viewModel: musicViewModel
                    )
                    .ignoresSafeArea()
                }

                // Solid overlay that fades in when scrolling to hide weather effects
                backgroundGradientColor
                    .ignoresSafeArea()
                    .opacity(scrollOverlayOpacity)

                // Time-of-day color overlay
                timeOfDayOverlay
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .drawingGroup()  // Composite all background layers into single render pass
            .ignoresSafeArea()  // Ensure composited result ignores safe area

            if viewModel.isLoading && viewModel.weatherData == nil {
                LoadingView()
                    .onAppear {
                        AppLogger.stateTransition(
                            category: AppLogger.ui,
                            from: "MainWeatherView",
                            to: "LoadingView",
                            context: "Fetching weather"
                        )
                    }
            } else if let error = viewModel.currentError {
                ErrorView(error: error) {
                    Task {
                        await viewModel.fetchWeather(latitude: latitude, longitude: longitude)
                    }
                }
                .onAppear {
                    AppLogger.stateTransition(
                        category: AppLogger.ui,
                        from: "LoadingView",
                        to: "ErrorView",
                        context: error.errorDescription ?? "Unknown error"
                    )
                }
            } else if let currentHour = viewModel.currentHourData {
                GeometryReader { screenGeometry in
                    ZStack(alignment: .top) {
                        ScrollView {
                            VStack(spacing: 0) {
                                Color.clear.frame(height: 0)
                                    .id("scrollTop")
                                // Main weather display - shorter to leave room for music bar and card peek
                                CurrentWeatherDisplay(
                                    weatherData: currentHour,
                                    placeName: placeName,
                                    scrollOffset: scrollOffset,
                                    screenHeight: screenGeometry.size.height
                                )
                                    .frame(height: screenGeometry.size.height - musicBarHeight - detailCardPeek)
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel(weatherAccessibilityLabel(for: currentHour))
                                .accessibilityAddTraits(.updatesFrequently)
                                .accessibilityFocused($isHourFocused)
                                .accessibilityAction(named: "Next hour") {
                                    viewModel.nextHour()
                                    triggerHaptic()
                                }
                                .accessibilityAction(named: "Previous hour") {
                                    viewModel.previousHour()
                                    triggerHaptic()
                                }
                                .onAppear {
                                    AppLogger.stateTransition(
                                        category: AppLogger.ui,
                                        from: "LoadingView",
                                        to: "CurrentWeatherDisplay",
                                        context: "Weather data ready"
                                    )
                                }

                            // Extended weather details - starts immediately after
                            ExtendedWeatherDetails(
                                weatherData: currentHour,
                                musicViewModel: musicViewModel,
                                viewportHeight: screenGeometry.size.height
                            )
                                .padding(.bottom, screenGeometry.safeAreaInsets.bottom)
                        }
                    }
                    .coordinateSpace(name: "scroll")
                    .scrollPosition($scrollPosition)
                    .onScrollGeometryChange(for: CGFloat.self) { geometry in
                        geometry.contentOffset.y
                    } action: { oldValue, newValue in
                        // Only update if the change is significant (> 5pt) to reduce view rebuilds
                        if abs(oldValue - newValue) > 5.0 {
                            scrollOffset = newValue
                        }
                    }
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea()
                    .onChange(of: viewModel.currentHourData?.time) { oldValue, newValue in
                        // Update sunrise/sunset cache when date changes
                        if let currentTime = newValue {
                            let calendar = Calendar.current

                            // Only recalculate if the day changed
                            let shouldRecalculate: Bool
                            if let cached = cachedDate {
                                shouldRecalculate = !calendar.isDate(cached, inSameDayAs: currentTime)
                            } else {
                                shouldRecalculate = true
                            }

                            if shouldRecalculate {
                                let (sunrise, sunset) = calculateSunriseSunset(for: currentTime, latitude: latitude, longitude: longitude)
                                cachedSunrise = sunrise
                                cachedSunset = sunset
                                cachedDate = currentTime
                            }
                        }
                    }

                        // Blur + darken behind the status bar and music bar once content
                        // scrolls under them, so rows don't collide with the clock.
                        Rectangle()
                            .fill(.ultraThinMaterial)
                            .overlay(Color.black.opacity(0.25))
                            .mask(
                                LinearGradient(
                                    stops: [
                                        .init(color: .black, location: 0),
                                        .init(color: .black, location: 0.6),
                                        .init(color: .clear, location: 1)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        .frame(height: screenGeometry.safeAreaInsets.top + 120)
                        .offset(y: -screenGeometry.safeAreaInsets.top)
                        .opacity(min(1, max(0, scrollOffset / 120)))
                        .allowsHitTesting(false)

                        // Sticky music bar at top (pill-shaped with margins)
                        if SpotifyConfig.hasValidCredentials {
                            StickyMusicBar(
                                weather: currentHour,
                                viewModel: musicViewModel
                            )
                        }
                    }
                }
            }
        }
        .task(id: "\(latitude),\(longitude)") {
            AppLogger.journeyStep(.appLaunch, step: "MainWeatherView appeared", metadata: [
                "latitude": String(format: "%.4f", latitude),
                "longitude": String(format: "%.4f", longitude)
            ])
            await viewModel.refreshIfNeeded(latitude: latitude, longitude: longitude)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await viewModel.refreshIfNeeded(latitude: latitude, longitude: longitude) }
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            // Roll over to the new hour (and its weather + songs) without a relaunch.
            viewModel.syncToCurrentHour()
        }
        .onChange(of: musicViewModel.tracks.first?.id) { oldValue, newValue in
            // Extract colors from album art when track changes
            Task {
                guard let track = musicViewModel.tracks.first,
                      let imageURL = track.album.bestImageURL else {
                    albumGradientColors = nil
                    return
                }

                albumGradientColors = await ColorExtractor.extractColors(from: imageURL)
            }
        }
    }

    // MARK: - Computed Properties

    private var scrollOverlayOpacity: Double {
        // Fade in solid overlay as we scroll down
        // geometry.contentOffset.y is positive when scrolling down
        let fadeDistance: CGFloat = 200

        if scrollOffset <= 0 {
            return 0.0
        } else if scrollOffset >= fadeDistance {
            return 1.0
        } else {
            // Interpolate between 0.0 and 1.0 as we scroll from 0 to fadeDistance
            let progress = scrollOffset / fadeDistance
            return progress
        }
    }

    private var timeOfDayOverlay: some View {
        let currentTime = viewModel.currentHourData?.time ?? Date()
        let calendar = Calendar.current

        // Use cached values or calculate if needed
        let sunrise = cachedSunrise
        let sunset = cachedSunset

        // Calculate night intensity based on sunrise/sunset
        var nightIntensity: Double = 0.0

        if let sunrise = sunrise, let sunset = sunset {
            // Use actual solar times
            let currentTimeInterval = currentTime.timeIntervalSinceReferenceDate
            let sunriseInterval = sunrise.timeIntervalSinceReferenceDate
            let sunsetInterval = sunset.timeIntervalSinceReferenceDate

            if currentTimeInterval >= sunriseInterval && currentTimeInterval < sunsetInterval {
                // Daytime (between sunrise and sunset): no overlay
                nightIntensity = 0.0
            } else if currentTimeInterval >= sunsetInterval {
                // Evening to midnight: gradually darken
                // Calculate time since sunset in hours
                let hoursSinceSunset = (currentTimeInterval - sunsetInterval) / 3600.0

                if hoursSinceSunset < 2.0 {
                    // First 2 hours after sunset: gradual transition
                    // 0 hours = 0.0, 2 hours = 0.75
                    nightIntensity = (hoursSinceSunset / 2.0) * 0.75
                } else {
                    // Full night: 75% opacity for darker, more stylized night
                    nightIntensity = 0.75
                }
            } else {
                // Before sunrise: gradually lighten
                // Calculate time until sunrise in hours
                let hoursUntilSunrise = (sunriseInterval - currentTimeInterval) / 3600.0

                if hoursUntilSunrise < 2.0 {
                    // Last 2 hours before sunrise: gradual transition
                    // 2 hours = 0.75, 0 hours = 0.0
                    nightIntensity = (hoursUntilSunrise / 2.0) * 0.75
                } else {
                    // Full night: 75% opacity for darker, more stylized night
                    nightIntensity = 0.75
                }
            }
        } else {
            // Fallback to simple hour-based calculation if solar calculation fails
            let hour = calendar.component(.hour, from: currentTime)
            if hour >= 6 && hour < 20 {
                nightIntensity = 0.0
            } else if hour >= 20 && hour <= 23 {
                let progress = Double(hour - 20) / 4.0
                nightIntensity = progress * 0.5
            } else {
                let progress = Double(6 - hour) / 6.0
                nightIntensity = progress * 0.5
            }
        }

        return Rectangle()
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.05, blue: 0.25),  // Deep blue-purple
                        Color(red: 0.02, green: 0.02, blue: 0.12)   // Very dark blue
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .opacity(nightIntensity)
            .blendMode(.multiply)
    }

    // Calculate sunrise and sunset times for a given date and location
    // Using simplified solar position algorithm
    private func calculateSunriseSunset(for date: Date, latitude: Double, longitude: Double) -> (sunrise: Date?, sunset: Date?) {
        var calendar = Calendar(identifier: .gregorian)
        let timeZone = viewModel.weatherData?.timeZone ?? .current
        calendar.timeZone = timeZone
        let dateComponents = calendar.dateComponents([.year, .month, .day], from: date)

        guard let year = dateComponents.year else {
            return (nil, nil)
        }

        // Calculate day of year
        guard let startOfYear = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let currentDate = calendar.date(from: dateComponents) else {
            return (nil, nil)
        }

        let dayOfYear = calendar.dateComponents([.day], from: startOfYear, to: currentDate).day! + 1

        // Solar declination approximation
        let declination = -23.44 * cos((360.0 / 365.0) * (Double(dayOfYear) + 10) * .pi / 180.0)
        let declinationRad = declination * .pi / 180.0
        let latRad = latitude * .pi / 180.0

        // Hour angle for sunrise/sunset
        let cosHourAngle = -tan(latRad) * tan(declinationRad)

        // Check if sun rises/sets at this latitude
        guard abs(cosHourAngle) <= 1.0 else {
            return (nil, nil)
        }

        let hourAngle = acos(cosHourAngle) * 180.0 / .pi

        // Solar noon in hours (UTC)
        let solarNoonUTC = 12.0 - (longitude / 15.0)

        // Sunrise and sunset in hours (UTC)
        let sunriseUTC = solarNoonUTC - (hourAngle / 15.0)
        let sunsetUTC = solarNoonUTC + (hourAngle / 15.0)

        // Convert to local time
        let timezoneOffset = Double(timeZone.secondsFromGMT(for: date)) / 3600.0

        let sunriseLocal = sunriseUTC + timezoneOffset
        let sunsetLocal = sunsetUTC + timezoneOffset

        // Create dates
        let startOfDay = calendar.startOfDay(for: date)

        let sunriseDate = startOfDay.addingTimeInterval(sunriseLocal * 3600.0)
        let sunsetDate = startOfDay.addingTimeInterval(sunsetLocal * 3600.0)

        return (sunriseDate, sunsetDate)
    }

    private var backgroundGradientColor: LinearGradient {
        // Use album art colors if available
        if let (color1, color2) = albumGradientColors {
            return LinearGradient(
                colors: [color1, color2],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        // Fall back to weather-based colors
        let weatherCode = viewModel.currentHourData?.wmoCode ?? 0
        let isNight = !(viewModel.currentHourData?.isDay ?? true)

        let colors: [Color]
        switch weatherCode {
        case 0: // Clear sky
            colors = isNight ?
                [Color(red: 0.1, green: 0.1, blue: 0.3), Color(red: 0.0, green: 0.0, blue: 0.1)] :
                [Color(red: 0.4, green: 0.75, blue: 1.0), Color(red: 0.95, green: 0.85, blue: 0.5)]  // Bright blue to golden yellow

        case 1, 2: // Mainly clear / Partly cloudy
            colors = isNight ?
                [Color(red: 0.15, green: 0.15, blue: 0.35), Color(red: 0.05, green: 0.05, blue: 0.15)] :
                [Color(red: 0.5, green: 0.7, blue: 0.9), Color(red: 0.3, green: 0.5, blue: 0.8)]

        case 3: // Overcast
            colors = [Color(red: 0.4, green: 0.4, blue: 0.5), Color(red: 0.3, green: 0.3, blue: 0.4)]

        case 45, 48: // Fog
            colors = [Color(red: 0.6, green: 0.6, blue: 0.6), Color(red: 0.5, green: 0.5, blue: 0.5)]

        case 51...57: // Drizzle
            colors = [Color(red: 0.5, green: 0.6, blue: 0.7), Color(red: 0.4, green: 0.5, blue: 0.6)]

        case 61...67: // Rain
            colors = [Color(red: 0.3, green: 0.4, blue: 0.5), Color(red: 0.2, green: 0.3, blue: 0.4)]

        case 71...77: // Snow
            colors = [Color(red: 0.7, green: 0.8, blue: 0.9), Color(red: 0.6, green: 0.7, blue: 0.8)]

        case 80...86: // Showers
            colors = [Color(red: 0.4, green: 0.5, blue: 0.6), Color(red: 0.3, green: 0.4, blue: 0.5)]

        case 95...99: // Thunderstorm
            colors = [Color(red: 0.2, green: 0.2, blue: 0.3), Color(red: 0.1, green: 0.1, blue: 0.2)]

        default:
            colors = [Color.blue, Color.indigo]
        }

        return LinearGradient(
            colors: colors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Haptic Feedback

    private func triggerHaptic() {
        let impact = UIImpactFeedbackGenerator(style: .light)
        impact.impactOccurred()
    }

    // MARK: - Accessibility

    private func weatherAccessibilityLabel(for data: HourlyWeatherPoint) -> String {
        let condition = WMOWeatherCode.from(code: data.wmoCode)
        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short
        let temperature = Int(TemperatureFormatter.celsiusToFahrenheit(data.temperature).rounded())
        let feelsLike = Int(TemperatureFormatter.celsiusToFahrenheit(data.apparentTemperature).rounded())

        return """
        \(timeFormatter.string(from: data.time)). \
        \(condition.description). \
        Temperature \(temperature) degrees Fahrenheit. \
        Feels like \(feelsLike) degrees. \
        \(condition.advisory)
        """
    }
}

// MARK: - Supporting Views

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
                .tint(.white)
            Text("Loading weather data...")
                .font(.headline)
                .foregroundStyle(.white)
        }
    }
}

struct ErrorView: View {
    let error: NetworkError
    let retryAction: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.yellow)

            Text("Oops!")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text(error.errorDescription ?? "An unknown error occurred")
                .font(.body)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Button(action: retryAction) {
                Label("Retry", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 15)
                    .background(Color.blue)
                    .foregroundStyle(.white)
                    .cornerRadius(10)
            }
        }
        .foregroundStyle(.white)
    }
}

struct HourIndicatorOverlay: View {
    let time: Date

    var body: some View {
        VStack(spacing: 8) {
            Text(timeString)
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text(dateString)
                .font(.headline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 15)
        .background(.ultraThinMaterial)
        .cornerRadius(20)
    }

    private var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: time)
    }

    private var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: time)
    }
}

#Preview {
    MainWeatherView(latitude: 37.3394, longitude: -121.895)
}
