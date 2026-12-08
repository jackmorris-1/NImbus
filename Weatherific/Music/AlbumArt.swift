//
//  AlbumArt.swift
//  Weatherific
//
//  The cover of the top song fills the whole screen behind the temperature, so a song
//  only "fits the weather" if its art does too. This file looks at a cover (the 64px
//  thumbnail is plenty) and scores it on:
//
//  • Palette fit  – do its colors belong to this sky? Rain wants slate blues and teals,
//                   golden hour wants amber and rose, a clear night wants deep indigo…
//  • Calm         – big quiet fields of color; collages, crowds and type read as noise.
//  • Legibility   – the middle sits under big white type; it can't be bright or busy.
//  • Beauty       – rich but not garish color for this weather, real tonal range.
//

import CoreGraphics
import Foundation
import UIKit
import OSLog

/// Measurements of one cover. All values 0…1 unless noted.
nonisolated struct AlbumArtFeatures: Sendable {
    /// Saturation/brightness-weighted share of the image in each 30° hue bin (12 bins).
    let hueWeights: [Double]
    let meanBrightness: Double
    let meanSaturation: Double
    /// Brightness of the central area where the temperature is drawn.
    let centerBrightness: Double
    /// Standard deviation of brightness (tonal range).
    let contrast: Double
    /// Hasler–Süsstrunk colorfulness, scaled so ~1 is very vivid.
    let colorfulness: Double
    /// Mean local gradient; high = busy / lots of type.
    let busyness: Double
    /// Share of 8×8 blocks that are nearly flat. High = calm fields of color (skies,
    /// water, minimal covers); low = collages, crowds, lots of type.
    let smoothness: Double
    /// Share of strong edges in the middle, where the temperature is drawn.
    let centerEdges: Double
    /// Full screen shows only the cover's middle vertical strip (a phone is ~0.46 as wide
    /// as it is tall). Strong edges across the top of that strip are usually a cropped
    /// title ("ou're Losing Me (F") — ugly as a background.
    let stripTopEdges: Double

    /// Share of strongly colored pixels; low = mostly greys/black/white.
    var chromaShare: Double { hueWeights.reduce(0, +) }
}

/// What a sky "looks like", as a target for album art.
nonisolated struct WeatherPalette: Sendable {
    /// Preferred hue ranges in degrees (lower, upper, weight 0…1); ranges may wrap past 360.
    let hues: [(Double, Double, Double)]
    let brightness: ClosedRange<Double>
    let saturation: ClosedRange<Double>
    /// Whether near-greyscale covers suit this weather (fog, overcast, snow).
    let welcomesMonochrome: Bool

    func fit(_ art: AlbumArtFeatures) -> Double {
        // Hue: how much of the cover's color mass lands in our hue ranges.
        let chroma = art.chromaShare
        var hueFit: Double
        if chroma < 0.06 {
            hueFit = welcomesMonochrome ? 0.85 : 0.3
        } else {
            var inRange = 0.0
            for (bin, mass) in art.hueWeights.enumerated() {
                let center = Double(bin) * 30 + 15
                let weight = hues.filter { Self.hue(center, isIn: ($0.0, $0.1)) }.map(\.2).max() ?? 0
                inRange += mass * weight
            }
            hueFit = inRange / chroma
            // Nearly-grey covers suit grey weather, but a strongly colored one has to earn it by hue.
            if welcomesMonochrome { hueFit = max(hueFit, min(1, max(0, 1 - chroma / 0.15))) }
        }

        let brightnessFit = Self.closeness(art.meanBrightness, to: brightness, tolerance: 0.25)
        let saturationFit = Self.closeness(art.meanSaturation, to: saturation, tolerance: 0.25)
        // Hue is the gate: a red cover can't fit a blue sky however right its brightness is.
        return hueFit * (0.55 + 0.45 * (0.6 * brightnessFit + 0.4 * saturationFit))
    }

    private static func hue(_ h: Double, isIn range: (Double, Double)) -> Bool {
        range.0 <= range.1 ? (h >= range.0 && h <= range.1) : (h >= range.0 || h <= range.1)
    }

    /// 1 inside the range, falling linearly to 0 at `tolerance` outside it.
    private static func closeness(_ value: Double, to range: ClosedRange<Double>, tolerance: Double) -> Double {
        if range.contains(value) { return 1 }
        let distance = value < range.lowerBound ? range.lowerBound - value : value - range.upperBound
        return max(0, 1 - distance / tolerance)
    }
}

extension WeatherVibe {
    /// The look of this weather, for matching album art. Hue weights: 1 = the sky's main
    /// color, lower = an accent that also belongs.
    nonisolated var palette: WeatherPalette {
        let night = period == .night
        let golden = period == .evening && (sky == .clear || sky == .partlyCloudy)

        switch sky {
        case .clear, .partlyCloudy:
            if night {
                // Indigo, violet, midnight teal; dark.
                return WeatherPalette(hues: [(200, 300, 1), (170, 200, 0.5)], brightness: 0.05...0.35, saturation: 0.2...0.8, welcomesMonochrome: false)
            }
            if golden {
                // Amber, coral, rose, dusk violet.
                return WeatherPalette(hues: [(330, 50, 1), (260, 330, 0.6)], brightness: 0.3...0.7, saturation: 0.4...0.95, welcomesMonochrome: false)
            }
            switch feel {
            case .hot, .warm:
                // Sun-bleached warm tones and pool / sky blues.
                return WeatherPalette(hues: [(10, 60, 1), (175, 215, 0.9)], brightness: 0.45...0.85, saturation: 0.45...1, welcomesMonochrome: false)
            case .mild:
                return WeatherPalette(hues: [(180, 220, 1), (20, 70, 0.8), (80, 150, 0.7)], brightness: 0.4...0.8, saturation: 0.35...0.9, welcomesMonochrome: false)
            case .cool, .cold, .freezing:
                // Crisp sky blue, a little autumn amber.
                return WeatherPalette(hues: [(185, 235, 1), (20, 45, 0.5)], brightness: 0.4...0.8, saturation: 0.2...0.7, welcomesMonochrome: false)
            }
        case .overcast:
            // Slate, blue-grey, muted earth.
            return WeatherPalette(hues: [(190, 240, 1), (20, 50, 0.6)], brightness: 0.2...0.55, saturation: 0.0...0.35, welcomesMonochrome: true)
        case .fog:
            return WeatherPalette(hues: [(180, 240, 1)], brightness: 0.35...0.75, saturation: 0.0...0.25, welcomesMonochrome: true)
        case .drizzle, .rain:
            // Rain-on-glass blues and teals, wet greens.
            return WeatherPalette(hues: [(160, 250, 1), (90, 160, 0.5)], brightness: 0.12...0.5, saturation: 0.1...0.55, welcomesMonochrome: true)
        case .heavyRain:
            return WeatherPalette(hues: [(190, 260, 1), (160, 190, 0.6)], brightness: 0.06...0.4, saturation: 0.1...0.55, welcomesMonochrome: true)
        case .storm:
            // Bruised violet and electric blue in the dark.
            return WeatherPalette(hues: [(220, 300, 1), (190, 220, 0.6)], brightness: 0.05...0.35, saturation: 0.2...0.8, welcomesMonochrome: true)
        case .snow:
            // Pale, cool, quiet.
            return WeatherPalette(hues: [(180, 230, 1)], brightness: night ? 0.2...0.55 : 0.5...0.9, saturation: 0.0...0.3, welcomesMonochrome: true)
        }
    }
}

/// Fetches and measures cover thumbnails, caching results for the app's lifetime.
actor AlbumArtAnalyzer {
    static let shared = AlbumArtAnalyzer()

    private var cache: [URL: AlbumArtFeatures] = [:]
    private var failed: Set<URL> = []

    func features(for url: URL) async -> AlbumArtFeatures? {
        if let cached = cache[url] { return cached }
        if failed.contains(url) { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 6
        let result: Result<(Data, URLResponse), Error>
        do { result = .success(try await URLSession.shared.data(for: request)) } catch { result = .failure(error) }
        guard case .success(let (data, _)) = result,
              let image = UIImage(data: data)?.cgImage,
              let features = Self.measure(image) else {
            if case .failure(let error) = result {
                AppLogger.music.error("Cover fetch failed: \(error.localizedDescription, privacy: .public)")
            }
            failed.insert(url)
            return nil
        }
        cache[url] = features
        return features
    }

    /// Measures many covers at once (bounded concurrency).
    func features(for urls: [URL]) async -> [URL: AlbumArtFeatures] {
        await withTaskGroup(of: (URL, AlbumArtFeatures?).self) { group in
            var results: [URL: AlbumArtFeatures] = [:]
            var pending = urls.makeIterator()
            for _ in 0..<min(12, urls.count) {
                if let url = pending.next() { group.addTask { (url, await self.features(for: url)) } }
            }
            for await (url, features) in group {
                if let features { results[url] = features }
                if let next = pending.next() { group.addTask { (next, await self.features(for: next)) } }
            }
            return results
        }
    }

    nonisolated static func measure(_ image: CGImage) -> AlbumArtFeatures? {
        let side = 64
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drew = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drew else { return nil }

        let count = Double(side * side)
        var hueWeights = [Double](repeating: 0, count: 12)
        var luma = [Double](repeating: 0, count: side * side)
        var sumB = 0.0, sumS = 0.0, centerB = 0.0, centerCount = 0.0
        var sumRG = 0.0, sumYB = 0.0, sumRG2 = 0.0, sumYB2 = 0.0
        let center = (side / 4)..<(side * 3 / 4)

        for y in 0..<side {
            for x in 0..<side {
                let i = (y * side + x) * 4
                let r = Double(pixels[i]) / 255, g = Double(pixels[i + 1]) / 255, b = Double(pixels[i + 2]) / 255
                let maxC = max(r, g, b), minC = min(r, g, b), delta = maxC - minC
                let v = maxC
                let s = maxC > 0 ? delta / maxC : 0
                // Perceived brightness (what matters for white type on top).
                let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
                luma[y * side + x] = l
                sumB += l
                sumS += s
                if center.contains(x) && center.contains(y) { centerB += l; centerCount += 1 }

                // Only clearly colored pixels vote for a hue.
                if s > 0.2 && v > 0.15 && delta > 0 {
                    var h: Double
                    if maxC == r { h = (g - b) / delta }
                    else if maxC == g { h = (b - r) / delta + 2 }
                    else { h = (r - g) / delta + 4 }
                    h = (h * 60).truncatingRemainder(dividingBy: 360)
                    if h < 0 { h += 360 }
                    hueWeights[min(11, Int(h / 30))] += s * v / count
                }

                let rg = r - g, yb = 0.5 * (r + g) - b
                sumRG += rg; sumYB += yb; sumRG2 += rg * rg; sumYB2 += yb * yb
            }
        }

        let meanB = sumB / count
        let variance = luma.reduce(0) { $0 + ($1 - meanB) * ($1 - meanB) } / count

        let meanRG = sumRG / count, meanYB = sumYB / count
        let stdRG = sqrt(max(0, sumRG2 / count - meanRG * meanRG))
        let stdYB = sqrt(max(0, sumYB2 / count - meanYB * meanYB))
        let colorfulness = (sqrt(stdRG * stdRG + stdYB * stdYB) + 0.3 * sqrt(meanRG * meanRG + meanYB * meanYB)) / 0.45

        // Edges: local gradient per pixel.
        let strip = Int(Double(side) * 0.27)..<Int(Double(side) * 0.73)
        let stripTop = 0..<Int(Double(side) * 0.3)
        var stripTopEdges = 0.0, stripTopCount = 0.0
        var gradientSum = 0.0, centerEdges = 0.0, centerEdgeCount = 0.0
        for y in 0..<(side - 1) {
            for x in 0..<(side - 1) {
                let here = luma[y * side + x]
                let g = abs(here - luma[y * side + x + 1]) + abs(here - luma[(y + 1) * side + x])
                gradientSum += g
                if center.contains(x) && center.contains(y) {
                    centerEdgeCount += 1
                    if g > 0.12 { centerEdges += 1 }
                }
                // Bitmap memory is top-down: row 0 is the top of the cover.
                if strip.contains(x) && stripTop.contains(y) {
                    stripTopCount += 1
                    if g > 0.12 { stripTopEdges += 1 }
                }
            }
        }

        // Smoothness: share of 8×8 blocks whose brightness barely varies.
        var flatBlocks = 0
        for by in stride(from: 0, to: side, by: 8) {
            for bx in stride(from: 0, to: side, by: 8) {
                var sum = 0.0, sumSq = 0.0
                for y in by..<(by + 8) {
                    for x in bx..<(bx + 8) {
                        let l = luma[y * side + x]
                        sum += l; sumSq += l * l
                    }
                }
                let mean = sum / 64
                if sqrt(max(0, sumSq / 64 - mean * mean)) < 0.05 { flatBlocks += 1 }
            }
        }
        let blockCount = Double((side / 8) * (side / 8))

        return AlbumArtFeatures(
            hueWeights: hueWeights,
            meanBrightness: meanB,
            meanSaturation: sumS / count,
            centerBrightness: centerCount > 0 ? centerB / centerCount : meanB,
            contrast: sqrt(variance),
            colorfulness: min(1.5, colorfulness),
            busyness: min(1.5, gradientSum / Double((side - 1) * (side - 1)) / 0.25),
            smoothness: Double(flatBlocks) / blockCount,
            centerEdges: centerEdgeCount > 0 ? centerEdges / centerEdgeCount : 0,
            stripTopEdges: stripTopCount > 0 ? stripTopEdges / stripTopCount : 0
        )
    }
}

/// Scores a cover for this weather, 0…1. Weights were tuned by eye on ~220 real covers
/// pulled from weather playlists (calm, atmospheric art up top; collages, crowds and
/// type-heavy covers at the bottom).
nonisolated enum AlbumArtScore {
    struct Breakdown: Sendable {
        let palette: Double
        let calm: Double
        let legibility: Double
        let beauty: Double
        /// 0…1 how clean the cover looks cropped to full screen (no chopped title up top).
        let fullScreenCrop: Double
        var total: Double { 0.35 * palette + 0.3 * calm + 0.2 * legibility + 0.15 * beauty }
    }

    static func score(_ art: AlbumArtFeatures, for vibe: WeatherVibe) -> Breakdown {
        let palette = vibe.palette.fit(art)

        // Calm: big quiet fields of color make the best full-screen backdrops.
        let calm = smoothstep(art.smoothness, from: 0.12, to: 0.65)

        // Legibility: white type sits in the middle, so it needs to be darkish and not busy there.
        let centerCalm = 1 - smoothstep(art.centerEdges, from: 0.12, to: 0.55)
        let darkEnough = max(0, min(1, (0.75 - art.centerBrightness) / 0.4))
        let legibility = darkEnough * (0.45 + 0.55 * centerCalm)

        // Beauty: color richness near what this weather wants, plus some tonal range.
        let colorTarget = vibe.palette.welcomesMonochrome ? 0.35 : 0.6
        let beauty = 0.7 * max(0, 1 - abs(art.colorfulness - colorTarget) / 0.6)
            + 0.3 * min(1, art.contrast / 0.15)

        let fullScreenCrop = 1 - smoothstep(art.stripTopEdges, from: 0.06, to: 0.25)

        return Breakdown(palette: palette, calm: calm, legibility: legibility, beauty: beauty, fullScreenCrop: fullScreenCrop)
    }

    private static func smoothstep(_ x: Double, from a: Double, to b: Double) -> Double {
        let t = max(0, min(1, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}
