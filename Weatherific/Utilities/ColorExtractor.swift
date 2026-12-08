//
//  ColorExtractor.swift
//  Weatherific
//

import SwiftUI
import UIKit

/// Pulls the two most common colors out of an image (e.g. album art) for gradients.
enum ColorExtractor {
    static func extractColors(from url: URL) async -> (Color, Color)? {
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data)?.cgImage else { return nil }
        return extractColors(from: image)
    }

    static func extractColors(from image: CGImage) -> (Color, Color)? {
        // Draw into a known RGBA layout. (Reading a UIGraphicsImageRenderer bitmap directly
        // gives BGRA on iOS, which swaps red and blue.)
        let side = 50
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drew = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drew else { return nil }

        // Bucket colors into 8 levels per channel and count.
        var counts: [Int: Int] = [:]
        for i in stride(from: 0, to: pixels.count, by: 4) where pixels[i + 3] >= 128 {
            let key = Int(pixels[i] / 32) << 6 | Int(pixels[i + 1] / 32) << 3 | Int(pixels[i + 2] / 32)
            counts[key, default: 0] += 1
        }
        let top = counts.sorted { $0.value > $1.value }.prefix(2).map(\.key)
        guard top.count == 2 else { return nil }

        // Darken for legible white text on top.
        func color(_ key: Int, brightness: Double) -> Color {
            Color(
                red: Double((key >> 6) & 7) * 32 / 255 * brightness,
                green: Double((key >> 3) & 7) * 32 / 255 * brightness,
                blue: Double(key & 7) * 32 / 255 * brightness
            )
        }
        return (color(top[0], brightness: 0.7), color(top[1], brightness: 0.5))
    }
}
