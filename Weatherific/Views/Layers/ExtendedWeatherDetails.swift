//
//  ExtendedWeatherDetails.swift
//  Weatherific
//
//  Created by TDD on 2025-10-14.
//

import SwiftUI

struct ExtendedWeatherDetails: View {
    let weatherData: HourlyWeatherPoint
    let musicViewModel: MusicRecommendationViewModel
    /// Height of the visible scroll area, for the fade-in-on-scroll trigger.
    var viewportHeight: CGFloat = 800
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @State private var showSection1 = false
    @State private var showSection2 = false
    @State private var showSection3 = false
    @State private var showSection4 = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Music
            SectionHeading("Music for this Weather")
            MusicRecommendationView(weather: weatherData, viewModel: musicViewModel)

            SectionHeading("Today's Vibe")

            // Poem-first layout with separated metrics
            VStack(spacing: 0) {
                // Light & Warmth
                VStack(spacing: 0) {
                    PoemBlock(line: lightAndWarmthCaption)
                        .padding(.top, 80)
                        .padding(.bottom, 24)

                    HStack(spacing: 9) {
                        SingleMetricBox(
                            icon: "sun.max.fill",
                            value: String(format: "%.1f", weatherData.uvIndex),
                            label: "UV"
                        )

                        SingleMetricBox(
                            icon: "cloud.fill",
                            value: "\(weatherData.cloudCover)%",
                            label: "Clouds"
                        )
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 45)
                }
                .opacity(reduceMotion ? 1 : (showSection1 ? 1 : 0))
                .blur(radius: reduceMotion ? 0 : (showSection1 ? 0 : 10))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.8), value: showSection1)
                .background(
                    GeometryReader { geometry in
                        Color.clear
                            .preference(key: Section1ViewportKey.self, value: geometry.frame(in: .named("scroll")).minY)
                    }
                )
                .onPreferenceChange(Section1ViewportKey.self) { minY in
                    if !reduceMotion {
                        let screenHeight = viewportHeight
                        // Trigger when section enters viewport (95% threshold)
                        if minY < screenHeight * 0.95 && minY > -200 {
                            showSection1 = true
                        }
                    }
                }

                // Air & Comfort
                VStack(spacing: 0) {
                    PoemBlock(line: airAndComfortCaption)
                        .padding(.top, 100)
                        .padding(.bottom, 24)

                    HStack(spacing: 9) {
                        SingleMetricBox(
                            icon: "humidity.fill",
                            value: "\(weatherData.relativeHumidity)%",
                            label: "Humidity"
                        )

                        SingleMetricBox(
                            icon: "gauge.medium",
                            value: pressureLevelLabel,
                            label: "Pressure"
                        )
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 45)
                }
                .opacity(reduceMotion ? 1 : (showSection2 ? 1 : 0))
                .blur(radius: reduceMotion ? 0 : (showSection2 ? 0 : 10))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.8), value: showSection2)
                .background(
                    GeometryReader { geometry in
                        Color.clear
                            .preference(key: Section2ViewportKey.self, value: geometry.frame(in: .named("scroll")).minY)
                    }
                )
                .onPreferenceChange(Section2ViewportKey.self) { minY in
                    if !reduceMotion {
                        let screenHeight = viewportHeight
                        if minY < screenHeight * 0.95 && minY > -200 {
                            showSection2 = true
                        }
                    }
                }

                // Movement
                VStack(spacing: 0) {
                    PoemBlock(line: movementCaption)
                        .padding(.top, 100)
                        .padding(.bottom, 24)

                    HStack(spacing: 9) {
                        SingleMetricBox(
                            icon: "wind",
                            value: windSpeedValue,
                            label: "Wind"
                        )

                        SingleMetricBox(
                            icon: "wind.circle",
                            value: windGustValue,
                            label: "Gusts"
                        )
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 45)
                }
                .opacity(reduceMotion ? 1 : (showSection3 ? 1 : 0))
                .blur(radius: reduceMotion ? 0 : (showSection3 ? 0 : 10))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.8), value: showSection3)
                .background(
                    GeometryReader { geometry in
                        Color.clear
                            .preference(key: Section3ViewportKey.self, value: geometry.frame(in: .named("scroll")).minY)
                    }
                )
                .onPreferenceChange(Section3ViewportKey.self) { minY in
                    if !reduceMotion {
                        let screenHeight = viewportHeight
                        if minY < screenHeight * 0.95 && minY > -200 {
                            showSection3 = true
                        }
                    }
                }

                // Your Mood Today
                VStack(alignment: .leading, spacing: 16) {
                    MoodPoemBlock(message: moodMessage)

                    Text("-nimbus")
                        .font(.system(size: 24, weight: .regular, design: .default))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white.opacity(0.3), .white.opacity(0.2)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                        .overlay(
                            Text("-nimbus")
                                .font(.system(size: 24, weight: .regular, design: .default))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.white.opacity(0.15), .clear, .white.opacity(0.1)],
                                        startPoint: .topLeading, endPoint: .bottomTrailing
                                    )
                                )
                                .blendMode(.overlay)
                        )
                        .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 40)
                }
                .padding(.top, 120)
                .padding(.bottom, 60)
                .opacity(reduceMotion ? 1 : (showSection4 ? 1 : 0))
                .blur(radius: reduceMotion ? 0 : (showSection4 ? 0 : 10))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.8), value: showSection4)
                .background(
                    GeometryReader { geometry in
                        Color.clear
                            .preference(key: Section4ViewportKey.self, value: geometry.frame(in: .named("scroll")).minY)
                    }
                )
                .onPreferenceChange(Section4ViewportKey.self) { minY in
                    if !reduceMotion {
                        let screenHeight = viewportHeight
                        if minY < screenHeight * 0.95 && minY > -200 {
                            showSection4 = true
                        }
                    }
                }
            }

        }
        .padding(.bottom, 32)
    }

    // MARK: - Computed Properties

    private var uvIndexCategory: String {
        switch weatherData.uvIndex {
        case 0..<3: return "Low"
        case 3..<6: return "Moderate"
        case 6..<8: return "High"
        case 8..<11: return "Very High"
        default: return "Extreme"
        }
    }

    private var uvIndexColor: Color {
        switch weatherData.uvIndex {
        case 0..<3: return .green
        case 3..<6: return .yellow
        case 6..<8: return .orange
        case 8..<11: return .red
        default: return .purple
        }
    }

    private var humidityComfort: String {
        switch weatherData.relativeHumidity {
        case 0..<30: return "Dry"
        case 30..<60: return "Comfortable"
        case 60..<80: return "Humid"
        default: return "Very humid"
        }
    }

    private var visibilityDescription: String {
        let miles = weatherData.visibility / 1609.34
        switch miles {
        case 0..<1: return "Very poor"
        case 1..<3: return "Poor"
        case 3..<6: return "Moderate"
        default: return "Excellent"
        }
    }

    private var cloudCoverDescription: String {
        switch weatherData.cloudCover {
        case 0..<25: return "Clear"
        case 25..<50: return "Partly cloudy"
        case 50..<75: return "Mostly cloudy"
        default: return "Overcast"
        }
    }

    private var windDirection: String {
        let directions = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let index = Int((Double(weatherData.windDirection10m) + 22.5) / 45.0) % 8
        return "From \(directions[index])"
    }

    private var visibilityValue: String {
        let miles = weatherData.visibility / 1609.34
        return miles >= 10 ? "10+ mi" : String(format: "%.1f mi", miles)
    }

    private var pressureInches: Double {
        weatherData.pressureMsl * 0.02953
    }

    private var pressureLevelLabel: String {
        switch pressureInches {
        case ..<29.65: return "Low"
        case 29.65..<30.20: return "Steady"
        default: return "High"
        }
    }

    private var pressureSubtitle: String {
        String(format: "%.2f inHg", pressureInches)
    }

    private var windSpeedValue: String {
        let mph = weatherData.windSpeed10m * 0.621371
        return String(format: "%.0f mph", mph)
    }

    private var windGustValue: String {
        let mph = weatherData.windGusts10m * 0.621371
        return String(format: "%.0f mph", mph)
    }

    // MARK: - Light & Warmth Section

    private var lightAndWarmthTitle: String {
        if weatherData.cloudCover > 70 {
            return "Soft Light"
        } else if weatherData.cloudCover >= 30 {
            return "Dim Light"
        } else {
            return "Open Light"
        }
    }

    private var lightAndWarmthCaption: String {
        if weatherData.cloudCover > 70 {
            return "The day isn't asking much of you."
        } else if weatherData.cloudCover >= 30 {
            return "You can move at a thoughtful pace."
        } else {
            return "The day is clear and spacious around you."
        }
    }

    private var lightAndWarmthMetrics: String {
        "(UV \(String(format: "%.1f", weatherData.uvIndex)) · Clouds \(weatherData.cloudCover)%)"
    }

    // MARK: - Air & Comfort Section

    private var airAndComfortTitle: String {
        if weatherData.relativeHumidity < 40 {
            return "Easy Air"
        } else if weatherData.relativeHumidity <= 60 {
            return "Balanced Air"
        } else {
            return "Heavy Air"
        }
    }

    private var airAndComfortCaption: String {
        if weatherData.relativeHumidity < 40 {
            return "You can breathe without effort today."
        } else if weatherData.relativeHumidity <= 60 {
            return "Your breath finds a steady rhythm."
        } else {
            return "You're allowed to take things slow."
        }
    }

    private var airAndComfortMetrics: String {
        "(Humidity \(weatherData.relativeHumidity)% · Pressure \(pressureLevelLabel))"
    }

    // MARK: - Movement Section

    private var movementTitle: String {
        let windMph = weatherData.windSpeed10m * 0.621371
        if windMph < 8 {
            return "Calm Breeze"
        } else if windMph <= 18 {
            return "Light Wind"
        } else {
            return "Strong Wind"
        }
    }

    private var movementCaption: String {
        let windMph = weatherData.windSpeed10m * 0.621371
        if windMph < 8 {
            return "Nothing is rushing you."
        } else if windMph <= 18 {
            return "You can keep a gentle pace."
        } else {
            return "You can stay close to yourself today."
        }
    }

    private var movementMetrics: String {
        "(Wind \(windSpeedValue) · Gusts \(windGustValue))"
    }

    // MARK: - Your Mood Today Section

    private var moodTitle: String {
        return "Your Mood Today"
    }

    private var moodMessage: String {
        // Count soft/easy/calm conditions
        var softCount = 0

        // Check Light & Warmth (soft = mostly cloudy)
        if weatherData.cloudCover > 70 {
            softCount += 1
        }

        // Check Air & Comfort (easy/balanced = humidity < 60)
        if weatherData.relativeHumidity < 60 {
            softCount += 1
        }

        // Check Movement (calm/light = wind < 18)
        let windMph = weatherData.windSpeed10m * 0.621371
        if windMph < 18 {
            softCount += 1
        }

        // Synthesize mood
        if softCount >= 2 {
            return "You don't have to push. You're allowed to move slowly and still be enough."
        } else if softCount == 1 {
            return "You're here. That's what matters today."
        } else {
            return "Be gentle with yourself. You're carrying more than you realize."
        }
    }
}

// MARK: - Section Heading

fileprivate struct SectionHeading: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.system(size: 28, weight: .bold))
            .foregroundStyle(.white.opacity(0.85))
            .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 32)
            .padding(.bottom, 16)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Poem Block (No Card, No Title)

fileprivate struct PoemBlock: View {
    let line: String

    var body: some View {
        // Affirmation line only - with glassmorphic effect
        Text(line)
            .font(.system(size: 24, weight: .regular, design: .default))
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        .white.opacity(0.3),
                        .white.opacity(0.2)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                Text(line)
                    .font(.system(size: 24, weight: .regular, design: .default))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.15),
                                .clear,
                                .white.opacity(0.1)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .blendMode(.overlay)
            )
            .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 2)
            .lineSpacing(10)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 40)
    }
}

// MARK: - Single Metric Box (Icon, Value, Label)

fileprivate struct SingleMetricBox: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Label in top-left corner
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .default))
                .foregroundStyle(.white.opacity(0.4))
                .textCase(.uppercase)

            // Icon and value horizontally centered
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(.white.opacity(0.6))

                Text(value)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .padding(.horizontal, 12)
        .background(.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - Mood Poem Block (Centered, No Card, No Title)

fileprivate struct MoodPoemBlock: View {
    let message: String

    var body: some View {
        // Message only - with glassmorphic effect
        Text(message)
            .font(.system(size: 24, weight: .regular, design: .default))
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        .white.opacity(0.3),
                        .white.opacity(0.2)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                Text(message)
                    .font(.system(size: 24, weight: .regular, design: .default))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.15),
                                .clear,
                                .white.opacity(0.1)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .blendMode(.overlay)
            )
            .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 2)
            .lineSpacing(10)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 40)
    }
}


#Preview {
    let mockData = HourlyWeatherPoint.sample(wmoCode: 3, temperature: 22.5)

    ScrollView {
        ExtendedWeatherDetails(
            weatherData: mockData,
            musicViewModel: MusicRecommendationViewModel(spotifyService: MockSpotifyService())
        )
    }
    .background(Color.blue.gradient)
}

// MARK: - Preference Keys for Viewport Detection

struct Section1ViewportKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct Section2ViewportKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct Section3ViewportKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct Section4ViewportKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
