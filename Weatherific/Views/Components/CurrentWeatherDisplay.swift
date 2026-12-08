//
//  CurrentWeatherDisplay.swift
//  Weatherific
//
//  Created by TDD on 2025-10-14.
//

import SwiftUI

struct CurrentWeatherDisplay: View {
    let weatherData: HourlyWeatherPoint
    var placeName: String? = nil
    let scrollOffset: CGFloat
    let screenHeight: CGFloat
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    private var weatherCondition: WMOWeatherCode {
        WMOWeatherCode.from(code: weatherData.wmoCode)
    }

    private var temperatureOpacity: Double {
        // Fade out temperature as we scroll down
        // Start fading at 0, fully transparent at 200pt
        let fadeDistance: CGFloat = 200

        if scrollOffset <= 0 {
            return 1.0
        } else if scrollOffset >= fadeDistance {
            return 0.0
        } else {
            return 1.0 - (scrollOffset / fadeDistance)
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Temperature display with glassmorphic text effect - centered
                VStack(spacing: 0) {
                    Spacer()

                    // Temperature display with optical centering
                    OpticallyBalancedTemperature(
                        temperature: weatherData.temperature,
                        dynamicTypeSize: dynamicTypeSize
                    )
                    .shadow(color: .white.opacity(0.3), radius: 20, x: 0, y: 0)
                    .shadow(color: .black.opacity(0.5), radius: 40, x: 0, y: 20)
                    .offset(y: scrollOffset * 0.3)
                    .opacity(temperatureOpacity)

                    // Weather poem with header
                    VStack(spacing: 4) {
                        if let placeName {
                            Label(placeName, systemImage: "location.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .textCase(.uppercase)
                                .tracking(1.2)
                                .foregroundStyle(.white.opacity(0.7))
                                .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 2)
                                .padding(.bottom, 6)
                                .transition(.opacity)
                        }

                        // "Today's weather is" header - dimmer
                        Text("Today's weather is")
                            .font(.system(size: 24, weight: .regular, design: .default))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(0.5),
                                        .white.opacity(0.4)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                Text("Today's weather is")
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
                            .shadow(color: .white.opacity(0.1), radius: 8, x: 0, y: 0)
                            .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 4)
                            .multilineTextAlignment(.center)

                        // Weather description poem - brighter
                        Text(weatherDescriptionText)
                            .font(.system(size: 24, weight: .regular, design: .default))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(0.85),
                                        .white.opacity(0.7)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                Text(weatherDescriptionText)
                                    .font(.system(size: 24, weight: .regular, design: .default))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [
                                                .white.opacity(0.3),
                                                .clear,
                                                .white.opacity(0.2)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .blendMode(.overlay)
                            )
                            .shadow(color: .white.opacity(0.2), radius: 10, x: 0, y: 0)
                            .shadow(color: .black.opacity(0.5), radius: 15, x: 0, y: 5)
                            .multilineTextAlignment(.center)
                    }
                    .lineSpacing(10)
                    // Sits just under the number (the ° used to take up layout space here).
                    .offset(y: (scrollOffset * 0.3) + 36)
                    .opacity(temperatureOpacity)
                    .padding(.horizontal, 32)

                    Spacer()
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    private var weatherDescriptionText: String {
        let temp = weatherData.temperature

        // Get base condition from WMO code
        switch weatherCondition {
        // Clear & Bright
        case .clearSky:
            if temp >= 30 {
                return "Hot air under bright, open sun."
            } else if temp >= 20 {
                return "Warm air and clear skies."
            } else if temp >= 10 {
                return "Clear sky and bright light."
            } else {
                return "Cold with clear, bright skies."
            }

        // Mainly Clear / Partly Cloudy
        case .mainlyClear, .partlyCloudy:
            if temp >= 30 {
                return "Hot with light clouds overhead."
            } else if temp >= 20 {
                return "Warm air with scattered clouds."
            } else if temp >= 10 {
                return "Cool air and light cloud cover."
            } else {
                return "Cold with light clouds above."
            }

        // Overcast
        case .overcast:
            if temp >= 30 {
                return "Hot beneath heavy cloud cover."
            } else if temp >= 20 {
                return "Warm with overcast skies."
            } else if temp >= 10 {
                return "Cool beneath cloudy skies."
            } else {
                return "Cold with low, heavy clouds."
            }

        // Fog
        case .fog, .depositingRimeFog:
            return "Fog in the air, low visibility."

        // Light Rain / Drizzle
        case .drizzleLight, .drizzleModerate, .rainSlight, .rainShowersSlight:
            return "Soft rain and cloudy skies."

        // Moderate Rain
        case .drizzleDense, .rainModerate, .rainShowersModerate:
            return "Steady rain and grey clouds."

        // Heavy Rain
        case .rainHeavy, .rainShowersViolent:
            return "Heavy rain and dark clouds."

        // Freezing Rain
        case .freezingDrizzleLight, .freezingDrizzleDense, .freezingRainLight, .freezingRainHeavy:
            return "Freezing rain, cold and slick."

        // Light Snow
        case .snowFallSlight, .snowShowersSlight:
            return "Light snow falling softly."

        // Heavy Snow
        case .snowFallModerate, .snowFallHeavy, .snowShowersHeavy, .snowGrains:
            return "Heavy snow and icy air."

        // Thunderstorm
        case .thunderstorm, .thunderstormSlightHail, .thunderstormHeavyHail:
            return "Thunder and lightning overhead."
        }
    }

    private var shouldAnimateIcon: Bool {
        // Animate for rain, snow, and cloud conditions
        [51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 99]
            .contains(weatherData.wmoCode)
    }

    private var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: weatherData.time)
    }
}

/// Temperature display with optical centering - the main number is centered,
/// with the degree symbol smaller and positioned in the upper-right
struct OpticallyBalancedTemperature: View {
    let temperature: Double
    let dynamicTypeSize: DynamicTypeSize

    private var temperatureValue: Int {
        let fahrenheit = TemperatureFormatter.celsiusToFahrenheit(temperature)
        return Int(fahrenheit.rounded())
    }

    private var mainFontSize: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 132 : 198
    }

    private var degreeFontSize: CGFloat {
        // Make degree symbol 35% of main font size
        mainFontSize * 0.35
    }

    var body: some View {
        ZStack(alignment: .center) {
            // Background blur layer for depth - reduced
            Text("\(temperatureValue)")
                .font(.custom("NewYorkLarge-Heavy", size: mainFontSize))
                .foregroundStyle(.white.opacity(0.05))
                .blur(radius: 10)
                .offset(y: 6)

            // Main temperature number with liquid glass effect
            Text("\(temperatureValue)")
                .font(.custom("NewYorkLarge-Heavy", size: mainFontSize))
                .foregroundStyle(liquidGlassGradient)
                .shadow(color: .white.opacity(0.4), radius: 1, x: -1, y: -1)
                .shadow(color: .black.opacity(0.2), radius: 3, x: 2, y: 2)
                .overlay(
                    // Glass reflection highlight - reduced blur
                    Text("\(temperatureValue)")
                        .font(.custom("NewYorkLarge-Heavy", size: mainFontSize))
                        .foregroundStyle(glassReflectionGradient)
                        .blendMode(.overlay)
                )
                .overlay(
                    // Shimmer effect - reduced opacity
                    Text("\(temperatureValue)")
                        .font(.custom("NewYorkLarge-Heavy", size: mainFontSize))
                        .foregroundStyle(shimmerGradient)
                        .blendMode(.softLight)
                        .opacity(0.7)
                )
                .background(
                    // Inner glow - reduced
                    Text("\(temperatureValue)")
                        .font(.custom("NewYorkLarge-Heavy", size: mainFontSize))
                        .foregroundStyle(.white)
                        .blur(radius: 4)
                        .opacity(0.15)
                )

        }
        // The degree sign hangs off the number's top-right corner, outside its bounds,
        // so the number itself stays optically centered. (It used to be placed with a
        // GeometryReader that stretched to the whole screen, which parked the ° in the
        // top-right corner of the phone instead.)
        .overlay(alignment: .topTrailing) {
            degreeSymbol
                .alignmentGuide(.trailing) { $0[.leading] - degreeFontSize * 0.05 }
                .alignmentGuide(.top) { $0[.top] - mainFontSize * 0.14 }
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity) // Allow centering in parent
    }

    private var degreeSymbol: some View {
        Text("°")
            .font(.custom("NewYorkLarge-Heavy", size: degreeFontSize))
            .foregroundStyle(liquidGlassGradient)
            .shadow(color: .white.opacity(0.4), radius: 1, x: -1, y: -1)
            .shadow(color: .black.opacity(0.2), radius: 3, x: 2, y: 2)
            .overlay(
                Text("°")
                    .font(.custom("NewYorkLarge-Heavy", size: degreeFontSize))
                    .foregroundStyle(glassReflectionGradient)
                    .blendMode(.overlay)
            )
            .background(
                Text("°")
                    .font(.custom("NewYorkLarge-Heavy", size: degreeFontSize))
                    .foregroundStyle(.white)
                    .blur(radius: 3)
                    .opacity(0.15)
            )
    }

    // Liquid glass base gradient - translucent with depth (lower opacity for glassmorphic effect)
    private var liquidGlassGradient: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.6),
                .white.opacity(0.5),
                .white.opacity(0.45),
                .white.opacity(0.4)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // Glass reflection gradient - bright highlight on top edge
    private var glassReflectionGradient: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.5),
                .white.opacity(0.25),
                .clear,
                .clear
            ],
            startPoint: .top,
            endPoint: .center
        )
    }

    // Shimmer gradient - subtle rainbow/iridescent effect (reduced for more transparency)
    private var shimmerGradient: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.25),
                .cyan.opacity(0.12),
                .clear,
                .blue.opacity(0.1),
                .white.opacity(0.2)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // Keep old gradient for backwards compatibility
    private var temperatureGradient: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.9),
                .white.opacity(0.6)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct WeatherIcon: View {
    let symbolName: String
    let animate: Bool

    @State private var isAnimating = false

    var body: some View {
        Image(systemName: symbolName)
            .symbolRenderingMode(.multicolor)
            .symbolEffect(.bounce, value: isAnimating)
            .onAppear {
                if animate {
                    startAnimation()
                }
            }
    }

    private func startAnimation() {
        Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
            isAnimating.toggle()
        }
    }
}

#Preview {
    let mockData = HourlyWeatherPoint.sample(wmoCode: 3, temperature: 22.5)

    CurrentWeatherDisplay(weatherData: mockData, scrollOffset: 0, screenHeight: 800)
        .background(Color.blue.gradient)
}
