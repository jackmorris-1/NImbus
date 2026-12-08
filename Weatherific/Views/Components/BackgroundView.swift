//
//  BackgroundView.swift
//  Weatherific
//
//  Created by TDD on 2025-10-14.
//

import SwiftUI
import Combine

struct BackgroundView: View {
    let weatherCode: Int
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var animationPhase: CGFloat = 0

    private var weatherCondition: WMOWeatherCode {
        WMOWeatherCode.from(code: weatherCode)
    }

    var body: some View {
        ZStack {
            // Base gradient
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: reduceMotion ? 0 : 2.0), value: weatherCode)

            // Weather-specific effects
            if !reduceMotion {
                weatherEffects
            }
        }
    }

    // MARK: - Gradient Colors

    private var gradientColors: [Color] {
        let hour = Calendar.current.component(.hour, from: Date())
        let isNight = hour < 6 || hour >= 20

        switch weatherCode {
        case 0: // Clear sky
            return isNight ?
                [Color(red: 0.1, green: 0.1, blue: 0.3), Color(red: 0.0, green: 0.0, blue: 0.1)] :
                [Color(red: 0.4, green: 0.75, blue: 1.0), Color(red: 0.95, green: 0.85, blue: 0.5)]  // Bright blue to golden yellow

        case 1, 2: // Mainly clear / Partly cloudy
            return isNight ?
                [Color(red: 0.15, green: 0.15, blue: 0.35), Color(red: 0.05, green: 0.05, blue: 0.15)] :
                [Color(red: 0.5, green: 0.7, blue: 0.9), Color(red: 0.3, green: 0.5, blue: 0.8)]

        case 3: // Overcast
            return [Color(red: 0.4, green: 0.4, blue: 0.5), Color(red: 0.3, green: 0.3, blue: 0.4)]

        case 45, 48: // Fog
            return [Color(red: 0.6, green: 0.6, blue: 0.6), Color(red: 0.5, green: 0.5, blue: 0.5)]

        case 51...57: // Drizzle
            return [Color(red: 0.5, green: 0.6, blue: 0.7), Color(red: 0.4, green: 0.5, blue: 0.6)]

        case 61...67: // Rain
            return [Color(red: 0.3, green: 0.4, blue: 0.5), Color(red: 0.2, green: 0.3, blue: 0.4)]

        case 71...77: // Snow
            return [Color(red: 0.7, green: 0.8, blue: 0.9), Color(red: 0.6, green: 0.7, blue: 0.8)]

        case 80...86: // Showers
            return [Color(red: 0.4, green: 0.5, blue: 0.6), Color(red: 0.3, green: 0.4, blue: 0.5)]

        case 95...99: // Thunderstorm
            return [Color(red: 0.2, green: 0.2, blue: 0.3), Color(red: 0.1, green: 0.1, blue: 0.2)]

        default:
            return [Color.blue, Color.indigo]
        }
    }

    // MARK: - Weather Effects

    @ViewBuilder
    private var weatherEffects: some View {
        switch weatherCode {
        case 0: // Clear sky
            ClearSkyEffect()

        case 1: // Mainly clear
            LightCloudEffect()

        case 2, 3: // Partly cloudy / Overcast
            CloudEffect()

        case 45, 48: // Fog
            FogEffect()

        case 51...67, 80...82: // Rain and drizzle
            RainEffect()

        case 71...77, 85...86: // Snow
            SnowEffect()

        case 95...99: // Thunderstorm
            ZStack {
                RainEffect()
                ThunderstormEffect()
            }

        default:
            EmptyView()
        }
    }
}

// MARK: - Clear Sky Effect

struct ClearSkyEffect: View {
    @State private var particles: [FloatingParticle] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(particles) { particle in
                    FloatingParticleView(particle: particle, screenWidth: geometry.size.width, screenHeight: geometry.size.height)
                }
            }
            .onAppear {
                // Subtle ambient particles - very gentle motion
                var particleArray: [FloatingParticle] = []

                // Sparse, slow-moving particles for depth
                for _ in 0..<15 {
                    particleArray.append(FloatingParticle(
                        x: CGFloat.random(in: 0...geometry.size.width),
                        y: CGFloat.random(in: 0...geometry.size.height),
                        speed: Double.random(in: 40...80),
                        size: CGFloat.random(in: 1...3),
                        opacity: Double.random(in: 0.1...0.3),
                        verticalDrift: CGFloat.random(in: 30...60)
                    ))
                }

                particles = particleArray
            }
        }
    }
}

struct FloatingParticle: Identifiable {
    let id = UUID()
    let x: CGFloat
    let y: CGFloat
    let speed: Double
    let size: CGFloat
    let opacity: Double
    let verticalDrift: CGFloat
}

struct FloatingParticleView: View {
    let particle: FloatingParticle
    let screenWidth: CGFloat
    let screenHeight: CGFloat
    @State private var xOffset: CGFloat = 0
    @State private var time: Double = 0

    var body: some View {
        let totalDistance = screenWidth + particle.size + 100

        Circle()
            .fill(
                RadialGradient(
                    gradient: Gradient(colors: [
                        Color.white.opacity(particle.opacity),
                        Color.white.opacity(particle.opacity * 0.3)
                    ]),
                    center: .center,
                    startRadius: 0,
                    endRadius: particle.size / 2
                )
            )
            .frame(width: particle.size, height: particle.size)
            .blur(radius: 1.5)
            .position(
                x: (xOffset.truncatingRemainder(dividingBy: totalDistance)) - particle.size,
                y: particle.y + sin(time) * particle.verticalDrift
            )
            .onAppear {
                xOffset = CGFloat.random(in: 0...totalDistance)
                time = Double.random(in: 0...(2 * .pi))

                // Horizontal drift
                withAnimation(.linear(duration: particle.speed).repeatForever(autoreverses: false)) {
                    xOffset = xOffset + totalDistance
                }

                // Vertical sine wave
                withAnimation(.linear(duration: Double.random(in: 8...15)).repeatForever(autoreverses: false)) {
                    time = time + (2 * .pi)
                }
            }
    }
}

// MARK: - Light Cloud Effect

struct LightCloudEffect: View {
    var body: some View {
        GeometryReader { geometry in
            // Just a few light wisps for "mainly clear" - 2 layers with fewer wisps
            ZStack {
                // Background wisps - very subtle
                CloudLayer(
                    geometry: geometry,
                    wispCount: 4,
                    speed: 100,
                    scale: 2.0,
                    opacity: 0.03,
                    blur: 30,
                    yOffset: 100
                )

                // Foreground wisps - slightly more visible
                CloudLayer(
                    geometry: geometry,
                    wispCount: 4,
                    speed: 50,
                    scale: 1.2,
                    opacity: 0.06,
                    blur: 15,
                    yOffset: -50
                )
            }
        }
    }
}

// MARK: - Fog Effect

struct FogEffect: View {
    @State private var fogLayers: [FogLayer] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(fogLayers) { layer in
                    FogLayerView(layer: layer, screenWidth: geometry.size.width, screenHeight: geometry.size.height)
                }
            }
            .onAppear {
                // Multiple slow-moving fog layers for immersive depth
                var layerArray: [FogLayer] = []

                // Deep background fog - very slow, large, diffuse
                for i in 0..<3 {
                    layerArray.append(FogLayer(
                        y: CGFloat(i) * geometry.size.height / 3 - 100,
                        speed: 150,
                        opacity: Double.random(in: 0.08...0.12),
                        scale: 4.0,
                        layer: 4
                    ))
                }

                // Mid-depth fog
                for i in 0..<4 {
                    layerArray.append(FogLayer(
                        y: CGFloat(i) * geometry.size.height / 4,
                        speed: 100,
                        opacity: Double.random(in: 0.12...0.18),
                        scale: 3.0,
                        layer: 2
                    ))
                }

                // Foreground fog - more dense and visible
                for i in 0..<3 {
                    layerArray.append(FogLayer(
                        y: CGFloat(i) * geometry.size.height / 3 + 50,
                        speed: 60,
                        opacity: Double.random(in: 0.18...0.25),
                        scale: 2.0,
                        layer: 0
                    ))
                }

                fogLayers = layerArray
            }
        }
    }
}

struct FogLayer: Identifiable {
    let id = UUID()
    let y: CGFloat
    let speed: Double
    let opacity: Double
    let scale: CGFloat
    let layer: Int
}

struct FogLayerView: View {
    let layer: FogLayer
    let screenWidth: CGFloat
    let screenHeight: CGFloat
    @State private var xOffset: CGFloat = 0

    var body: some View {
        let fogWidth: CGFloat = 800 * layer.scale
        let totalDistance = screenWidth + fogWidth

        // Diffuse fog bank - multiple overlapping gradients
        ZStack {
            // Main fog mass
            ForEach(0..<5, id: \.self) { i in
                Ellipse()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [
                                Color.white.opacity(layer.opacity * 0.8),
                                Color.white.opacity(layer.opacity * 0.4),
                                Color.white.opacity(layer.opacity * 0.1),
                                Color.white.opacity(0)
                            ]),
                            center: .center,
                            startRadius: 0,
                            endRadius: 150 * layer.scale
                        )
                    )
                    .frame(width: 300 * layer.scale, height: 200 * layer.scale)
                    .offset(
                        x: CGFloat(i * 120) * layer.scale - 100,
                        y: CGFloat(sin(Double(i) * 0.7)) * 40 * layer.scale
                    )
            }
        }
        .blur(radius: 15 + CGFloat(layer.layer) * 8)
        .offset(x: xOffset.truncatingRemainder(dividingBy: totalDistance) - fogWidth, y: layer.y)
        .onAppear {
            xOffset = CGFloat.random(in: 0...totalDistance)

            withAnimation(.linear(duration: layer.speed).repeatForever(autoreverses: false)) {
                xOffset = xOffset + totalDistance
            }
        }
    }
}

// MARK: - Rain Effect

struct RainEffect: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background rain layer - slower, lighter
                RainLayer(
                    geometry: geometry,
                    dropCount: 40,
                    speed: 3.0,
                    lengthRange: 15...25,
                    opacityRange: 0.1...0.2,
                    widthMultiplier: 0.9,
                    blur: 1.0
                )

                // Mid-ground rain layer - moderate
                RainLayer(
                    geometry: geometry,
                    dropCount: 50,
                    speed: 2.0,
                    lengthRange: 20...35,
                    opacityRange: 0.2...0.35,
                    widthMultiplier: 1.2,
                    blur: 0.5
                )

                // Foreground rain layer - fastest, most visible
                RainLayer(
                    geometry: geometry,
                    dropCount: 30,
                    speed: 1.2,
                    lengthRange: 25...45,
                    opacityRange: 0.35...0.5,
                    widthMultiplier: 1.5,
                    blur: 0.0
                )
            }
        }
    }
}

struct RainLayer: View {
    let geometry: GeometryProxy
    let dropCount: Int
    let speed: Double
    let lengthRange: ClosedRange<CGFloat>
    let opacityRange: ClosedRange<Double>
    let widthMultiplier: CGFloat
    let blur: CGFloat

    @State private var startTime: Date = Date()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0/30.0)) { context in
            let elapsedTime = context.date.timeIntervalSince(startTime)

            Canvas { context, size in
                // Draw rain drops
                for i in 0..<dropCount {
                    let seed = Double(i) * 123.456
                    let x = CGFloat(sin(seed) * 0.5 + 0.5) * size.width
                    let length = lengthRange.lowerBound + CGFloat(sin(seed * 1.7)) * (lengthRange.upperBound - lengthRange.lowerBound)
                    let opacity = opacityRange.lowerBound + sin(seed * 2.3) * 0.5 + 0.5 * (opacityRange.upperBound - opacityRange.lowerBound)

                    // Calculate vertical position with wrapping
                    let dropSpeed = speed * (0.8 + sin(seed * 3.1) * 0.4) // Vary speed per drop
                    let totalDistance = size.height + length + 100
                    let progress = (elapsedTime / dropSpeed).truncatingRemainder(dividingBy: 1.0)
                    let y = -length - 50 + (totalDistance * progress)

                    // Draw the rain drop
                    let rect = CGRect(x: x - widthMultiplier / 2, y: y, width: widthMultiplier, height: length)

                    let gradient = Gradient(colors: [
                        .white.opacity(opacity * 0.3),
                        .white.opacity(opacity),
                        .white.opacity(opacity * 0.8)
                    ])

                    context.fill(
                        Path(rect),
                        with: .linearGradient(
                            gradient,
                            startPoint: CGPoint(x: rect.midX, y: rect.minY),
                            endPoint: CGPoint(x: rect.midX, y: rect.maxY)
                        )
                    )
                }
            }
            .blur(radius: blur)
        }
        .onAppear {
            // Random start phase for each layer
            startTime = Date().addingTimeInterval(-Double.random(in: 0...speed))
        }
    }
}

// MARK: - Snow Effect

struct SnowEffect: View {
    @State private var flakes: [Snowflake] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(flakes) { flake in
                    SnowflakeView(flake: flake, screenWidth: geometry.size.width, screenHeight: geometry.size.height)
                }
            }
            .onAppear {
                // Create persistent snowflakes across depth layers
                var flakeArray: [Snowflake] = []

                // Background snow - smallest, slowest, most diffuse
                for _ in 0..<30 {
                    flakeArray.append(Snowflake(
                        x: CGFloat.random(in: 0...geometry.size.width),
                        speed: CGFloat.random(in: 180...250),
                        size: CGFloat.random(in: 2...4),
                        opacity: Double.random(in: 0.3...0.5),
                        drift: CGFloat.random(in: 15...30),
                        layer: 2
                    ))
                }

                // Mid-ground snow - moderate
                for _ in 0..<25 {
                    flakeArray.append(Snowflake(
                        x: CGFloat.random(in: 0...geometry.size.width),
                        speed: CGFloat.random(in: 120...180),
                        size: CGFloat.random(in: 4...7),
                        opacity: Double.random(in: 0.5...0.7),
                        drift: CGFloat.random(in: 25...45),
                        layer: 1
                    ))
                }

                // Foreground snow - largest, fastest, most visible
                for _ in 0..<20 {
                    flakeArray.append(Snowflake(
                        x: CGFloat.random(in: 0...geometry.size.width),
                        speed: CGFloat.random(in: 70...120),
                        size: CGFloat.random(in: 6...12),
                        opacity: Double.random(in: 0.7...0.9),
                        drift: CGFloat.random(in: 35...60),
                        layer: 0
                    ))
                }

                flakes = flakeArray
            }
        }
    }
}

struct Snowflake: Identifiable {
    let id = UUID()
    let x: CGFloat
    let speed: CGFloat
    let size: CGFloat
    let opacity: Double
    let drift: CGFloat // horizontal drift amount
    let layer: Int
}

struct SnowflakeView: View {
    let flake: Snowflake
    let screenWidth: CGFloat
    let screenHeight: CGFloat
    @State private var yOffset: CGFloat = 0
    @State private var time: Double = 0

    var body: some View {
        let totalDistance = screenHeight + flake.size + 100

        Circle()
            .fill(
                RadialGradient(
                    gradient: Gradient(colors: [
                        Color.white.opacity(flake.opacity),
                        Color.white.opacity(flake.opacity * 0.6)
                    ]),
                    center: .center,
                    startRadius: 0,
                    endRadius: flake.size / 2
                )
            )
            .frame(width: flake.size, height: flake.size)
            .blur(radius: CGFloat(flake.layer) * 0.8)
            .position(
                x: flake.x + sin(time) * flake.drift,
                y: (yOffset.truncatingRemainder(dividingBy: totalDistance)) - 50
            )
            .onAppear {
                // Start at random position for seamless appearance
                yOffset = CGFloat.random(in: 0...totalDistance)
                time = Double.random(in: 0...(2 * .pi))

                // Vertical fall - infinite seamless loop
                withAnimation(.linear(duration: flake.speed / 60).repeatForever(autoreverses: false)) {
                    yOffset = yOffset + totalDistance
                }

                // Horizontal drift - gentle sine wave
                withAnimation(.linear(duration: Double.random(in: 3...6)).repeatForever(autoreverses: false)) {
                    time = time + (2 * .pi)
                }
            }
    }
}

// MARK: - Cloud Effect

struct CloudEffect: View {
    var body: some View {
        GeometryReader { geometry in
            // Create infinite scrolling cloud layers
            // Each layer wraps independently for seamless looping
            ZStack {
                // Layer 1: Far distant atmospheric haze - slowest, largest
                CloudLayer(
                    geometry: geometry,
                    wispCount: 8,
                    speed: 180,
                    scale: 4.5,
                    opacity: 0.024,
                    blur: 50,
                    yOffset: -100
                )

                // Layer 2: Distant clouds - large formations
                CloudLayer(
                    geometry: geometry,
                    wispCount: 10,
                    speed: 140,
                    scale: 3.5,
                    opacity: 0.04,
                    blur: 38,
                    yOffset: 0
                )

                // Layer 3: Mid-distant - visible structure
                CloudLayer(
                    geometry: geometry,
                    wispCount: 12,
                    speed: 100,
                    scale: 2.5,
                    opacity: 0.064,
                    blur: 28,
                    yOffset: 50
                )

                // Layer 4: Mid-range - clear definition
                CloudLayer(
                    geometry: geometry,
                    wispCount: 15,
                    speed: 70,
                    scale: 1.8,
                    opacity: 0.096,
                    blur: 18,
                    yOffset: -30
                )

                // Layer 5: Close - detailed wisps
                CloudLayer(
                    geometry: geometry,
                    wispCount: 18,
                    speed: 45,
                    scale: 1.2,
                    opacity: 0.128,
                    blur: 12,
                    yOffset: 80
                )

                // Layer 6: Very close - passing wisps
                CloudLayer(
                    geometry: geometry,
                    wispCount: 12,
                    speed: 28,
                    scale: 0.8,
                    opacity: 0.16,
                    blur: 6,
                    yOffset: -60
                )
            }
        }
    }
}

struct CloudLayer: View {
    let geometry: GeometryProxy
    let wispCount: Int
    let speed: Double
    let scale: CGFloat
    let opacity: Double
    let blur: CGFloat
    let yOffset: CGFloat

    @State private var startTime: Date = Date()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0/30.0)) { context in
            let elapsedTime = context.date.timeIntervalSince(startTime)

            Canvas { context, size in
                // Calculate continuous scroll position
                let progress = (elapsedTime / speed).truncatingRemainder(dividingBy: 1.0)
                let baseX = -size.width * progress

                // Draw THREE copies to ensure seamless wrapping with no gaps
                for copyIndex in 0..<3 {
                    let copyOffset = baseX + (size.width * CGFloat(copyIndex))

                    // Distribute wisps across the width
                    for i in 0..<wispCount {
                        let wispX = copyOffset + (size.width / CGFloat(wispCount)) * CGFloat(i)
                        let wispY = (size.height / 3) + yOffset + CGFloat(sin(Double(i) * 0.5)) * 120

                        // Create organic wispy cloud formation
                        drawCloudWisp(
                            in: context,
                            at: CGPoint(x: wispX, y: wispY),
                            size: size,
                            index: i,
                            scale: scale,
                            opacity: opacity
                        )
                    }
                }
            }
            .blur(radius: blur)
        }
        .onAppear {
            // Random start phase for each layer
            startTime = Date().addingTimeInterval(-Double.random(in: 0...speed))
        }
    }

    private func drawCloudWisp(in context: GraphicsContext, at position: CGPoint, size: CGSize, index: Int, scale: CGFloat, opacity: Double) {
        // Each wisp is composed of multiple overlapping blobs
        let seed = Double(index)

        // Main body - 3 large overlapping circles
        for j in 0..<3 {
            let offset = CGFloat(j - 1) * 80 * scale
            let jitter = CGFloat(sin(seed + Double(j) * 1.3)) * 40 * scale

            let blobSize = CGSize(
                width: (200 + CGFloat(sin(seed + Double(j))) * 50) * scale,
                height: (160 + CGFloat(cos(seed + Double(j))) * 40) * scale
            )

            let rect = CGRect(
                x: position.x + offset + jitter - blobSize.width / 2,
                y: position.y - blobSize.height / 2,
                width: blobSize.width,
                height: blobSize.height
            )

            let gradient = Gradient(colors: [
                .white.opacity(opacity * 0.9),
                .white.opacity(opacity * 0.5),
                .white.opacity(opacity * 0.2),
                .white.opacity(0)
            ])

            context.fill(
                Ellipse().path(in: rect),
                with: .radialGradient(
                    gradient,
                    center: CGPoint(x: rect.midX, y: rect.midY),
                    startRadius: 0,
                    endRadius: min(blobSize.width, blobSize.height) / 2
                )
            )
        }

        // Detail wisps - 5 smaller trailing formations
        for j in 0..<5 {
            let offset = CGFloat(j) * 60 * scale - 100 * scale
            let vertJitter = CGFloat(sin(seed + Double(j) * 2.1)) * 30 * scale

            let wispSize = CGSize(
                width: (100 + CGFloat(sin(seed + Double(j) * 1.7)) * 30) * scale,
                height: (80 + CGFloat(cos(seed + Double(j) * 1.5)) * 25) * scale
            )

            let rect = CGRect(
                x: position.x + offset - wispSize.width / 2,
                y: position.y + vertJitter - wispSize.height / 2,
                width: wispSize.width,
                height: wispSize.height
            )

            let gradient = Gradient(colors: [
                .white.opacity(opacity * 1.0),
                .white.opacity(opacity * 0.6),
                .white.opacity(opacity * 0.2),
                .white.opacity(0)
            ])

            context.fill(
                Ellipse().path(in: rect),
                with: .radialGradient(
                    gradient,
                    center: CGPoint(x: rect.midX, y: rect.midY),
                    startRadius: 0,
                    endRadius: min(wispSize.width, wispSize.height) / 2
                )
            )
        }
    }
}

// MARK: - Thunderstorm Effect

struct ThunderstormEffect: View {
    @State private var flashes: [LightningFlash] = []

    var body: some View {
        ZStack {
            ForEach(flashes) { flash in
                LightningFlashView(flash: flash)
            }
        }
        .onAppear {
            // Create multiple lightning flash instances with varied timing
            // This creates a more dynamic, natural thunderstorm feel
            var flashArray: [LightningFlash] = []

            // Distant lightning - subtle, slow flashes in background
            for i in 0..<3 {
                flashArray.append(LightningFlash(
                    initialDelay: Double(i) * 4.0,
                    interval: Double.random(in: 8...15),
                    intensity: Double.random(in: 0.08...0.15),
                    duration: Double.random(in: 0.15...0.25),
                    layer: 2
                ))
            }

            // Mid-range lightning - moderate brightness
            for i in 0..<2 {
                flashArray.append(LightningFlash(
                    initialDelay: Double(i) * 5.0 + 2.0,
                    interval: Double.random(in: 6...12),
                    intensity: Double.random(in: 0.15...0.25),
                    duration: Double.random(in: 0.12...0.2),
                    layer: 1
                ))
            }

            // Close lightning - bright, dramatic flashes
            for i in 0..<2 {
                flashArray.append(LightningFlash(
                    initialDelay: Double(i) * 6.0 + 3.0,
                    interval: Double.random(in: 5...10),
                    intensity: Double.random(in: 0.25...0.4),
                    duration: Double.random(in: 0.08...0.15),
                    layer: 0
                ))
            }

            flashes = flashArray
        }
    }
}

struct LightningFlash: Identifiable {
    let id = UUID()
    let initialDelay: Double
    let interval: Double
    let intensity: Double
    let duration: Double
    let layer: Int
}

struct LightningFlashView: View {
    let flash: LightningFlash
    @State private var opacity: Double = 0
    @State private var flickerPhase: Int = 0

    var body: some View {
        Rectangle()
            .fill(Color.white)
            .opacity(opacity * flash.intensity)
            .ignoresSafeArea()
            .onAppear {
                scheduleNextFlash(initialDelay: flash.initialDelay)
            }
    }

    private func scheduleNextFlash(initialDelay: Double) {
        // Wait for initial delay plus random variance
        let delay = initialDelay + Double.random(in: 0...2)

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            performFlash()
        }
    }

    private func performFlash() {
        // Lightning often has multiple quick flickers
        let shouldFlicker = Bool.random()

        if shouldFlicker {
            // Multi-flicker flash (more dramatic)
            performFlicker(count: Int.random(in: 2...4), completion: {
                scheduleNextInterval()
            })
        } else {
            // Single smooth flash
            withAnimation(.easeIn(duration: flash.duration * 0.3)) {
                opacity = 1.0
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + flash.duration * 0.3) {
                withAnimation(.easeOut(duration: flash.duration * 0.7)) {
                    opacity = 0
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + flash.duration * 0.7) {
                    scheduleNextInterval()
                }
            }
        }
    }

    private func performFlicker(count: Int, completion: @escaping () -> Void) {
        guard count > 0 else {
            completion()
            return
        }

        // Quick flash
        withAnimation(.linear(duration: 0.05)) {
            opacity = 1.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.linear(duration: 0.05)) {
                opacity = 0
            }

            // Brief pause between flickers
            DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 0.05...0.15)) {
                performFlicker(count: count - 1, completion: completion)
            }
        }
    }

    private func scheduleNextInterval() {
        // Wait for the interval plus some randomness
        let variance = flash.interval * 0.3
        let nextDelay = flash.interval + Double.random(in: -variance...variance)

        DispatchQueue.main.asyncAfter(deadline: .now() + nextDelay) {
            performFlash()
        }
    }
}

#Preview {
    VStack {
        BackgroundView(weatherCode: 3)
            .frame(height: 300)
            .overlay {
                Text("Overcast (should have moving clouds)")
                    .font(.title3)
                    .foregroundStyle(.white)
            }

        BackgroundView(weatherCode: 61)
            .frame(height: 300)
            .overlay {
                Text("Rain")
                    .font(.largeTitle)
                    .foregroundStyle(.white)
            }

        BackgroundView(weatherCode: 71)
            .frame(height: 300)
            .overlay {
                Text("Snow")
                    .font(.largeTitle)
                    .foregroundStyle(.white)
            }
    }
}
