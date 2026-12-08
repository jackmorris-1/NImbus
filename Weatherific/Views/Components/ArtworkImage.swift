//
//  ArtworkImage.swift
//  Weatherific
//
//  Album art loader. SwiftUI's AsyncImage cancels its download whenever the view
//  re-renders mid-load (scrolling, timers, the music bar updating) and then sits in its
//  failure state forever — which left the full-screen cover blank. This loads through a
//  shared cache, survives re-renders, and retries once on failure.
//

import SwiftUI
import UIKit
import OSLog

struct ArtworkImage<Placeholder: View>: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    @ViewBuilder var placeholder: () -> Placeholder

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity)
            } else {
                placeholder()
            }
        }
        .animation(.easeOut(duration: 0.35), value: image)
        .task(id: url) {
            guard let url else { image = nil; return }
            if let cached = ArtworkCache.shared.cached(url) {
                image = cached
                return
            }
            image = await ArtworkCache.shared.load(url)
            if image == nil {
                AppLogger.ui.error("Artwork failed to load: \(url.lastPathComponent, privacy: .public)")
            }
        }
    }
}

extension ArtworkImage where Placeholder == Color {
    init(url: URL?, contentMode: ContentMode = .fill) {
        self.init(url: url, contentMode: contentMode) { Color.clear }
    }
}

/// Decoded images in memory, shared by every view, with in-flight requests de-duplicated.
final class ArtworkCache {
    static let shared = ArtworkCache()

    private let memory = NSCache<NSURL, UIImage>()
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    private init() {
        memory.countLimit = 120
    }

    func cached(_ url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    func load(_ url: URL) async -> UIImage? {
        if let cached = cached(url) { return cached }
        if let task = inFlight[url] { return await task.value }

        // Unstructured on purpose: a view disappearing shouldn't cancel a download other views want.
        let task = Task<UIImage?, Never> {
            for attempt in 0..<2 {
                if let (data, response) = try? await URLSession.shared.data(from: url),
                   (response as? HTTPURLResponse)?.statusCode == 200,
                   let image = await Self.decode(data) {
                    return image
                }
                if attempt == 0 { try? await Task.sleep(for: .milliseconds(400)) }
            }
            return nil
        }
        inFlight[url] = task
        let image = await task.value
        inFlight[url] = nil
        if let image { memory.setObject(image, forKey: url as NSURL) }
        return image
    }

    /// Warms the cache, e.g. for the next full-screen cover.
    func prefetch(_ urls: [URL]) {
        for url in urls where cached(url) == nil {
            Task { _ = await load(url) }
        }
    }

    @concurrent
    private static func decode(_ data: Data) async -> UIImage? {
        UIImage(data: data)?.preparingForDisplay()
    }
}
