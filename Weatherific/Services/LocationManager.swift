//
//  LocationManager.swift
//  Weatherific
//

import Foundation
import OSLog
import CoreLocation
import MapKit
import Observation

/// Finds where the user is and what the place is called.
///
/// Always asks CoreLocation first (device GPS, or the simulator's Features ▸ Location).
/// Falls back to network (IP) location when permission is denied, GPS fails, or no fix
/// arrives within a few seconds — so the app never dead-ends on a location screen.
@Observable
final class LocationManager: NSObject, CLLocationManagerDelegate {
    enum Source: String { case gps, network }

    private(set) var currentLocation: CLLocation?
    private(set) var placeName: String?
    private(set) var source: Source?
    private(set) var errorMessage: String?
    private(set) var isLoading = false
    /// True when permission was refused, so the UI can offer a way to turn it on.
    private(set) var isDenied = false

    private let manager = CLLocationManager()
    private var timeoutTask: Task<Void, Never>?
    private var lastFix: Date?

    /// How long to wait for a GPS fix before using network location.
    private let gpsTimeout: Duration = .seconds(10)
    /// Re-locate when returning to the app after this long.
    private let staleAfter: TimeInterval = 15 * 60

    override init() {
        super.init()
        manager.delegate = self
        // City-block accuracy is plenty for weather and resolves much faster than "best".
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestLocation() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization() // continues in locationManagerDidChangeAuthorization
        case .authorizedWhenInUse, .authorizedAlways:
            startGPS()
        case .denied, .restricted:
            isDenied = true
            useNetworkLocation(reason: "permission denied")
        @unknown default:
            useNetworkLocation(reason: "unknown authorization")
        }
    }

    /// Called when the app comes back to the foreground.
    func refreshIfStale() {
        guard let lastFix, Date().timeIntervalSince(lastFix) > staleAfter else { return }
        requestLocation()
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        isDenied = status == .denied || status == .restricted
        guard isLoading else { return }
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            startGPS()
        case .denied, .restricted:
            useNetworkLocation(reason: "permission denied")
        default:
            break // still waiting on the permission prompt
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Take the first fix that's good enough for weather (city-block to a few km),
        // instead of waiting for the radio to settle on a precise one.
        guard isLoading, let location = locations.last(where: { $0.horizontalAccuracy >= 0 && $0.horizontalAccuracy <= 3_000 }) else { return }
        manager.stopUpdatingLocation()
        succeed(location, source: .gps)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard isLoading else { return }
        if (error as? CLError)?.code == .locationUnknown { return } // transient; keep listening until the timeout
        manager.stopUpdatingLocation()
        if (error as? CLError)?.code == .denied { isDenied = true }
        useNetworkLocation(reason: "gps failed: \(error.localizedDescription)")
    }

    // MARK: - Private

    private func startGPS() {
        // A recent fix the system already has is instant and plenty for weather.
        if let cached = manager.location, -cached.timestamp.timeIntervalSinceNow < 10 * 60,
           cached.horizontalAccuracy >= 0, cached.horizontalAccuracy <= 3_000 {
            succeed(cached, source: .gps)
            return
        }
        manager.startUpdatingLocation()
        timeoutTask?.cancel()
        timeoutTask = Task { [gpsTimeout] in
            try? await Task.sleep(for: gpsTimeout)
            guard !Task.isCancelled, self.isLoading else { return }
            self.manager.stopUpdatingLocation()
            self.useNetworkLocation(reason: "gps timed out")
        }
    }

    private func useNetworkLocation(reason: String) {
        timeoutTask?.cancel()
        AppLogger.location.info("Using network location (\(reason, privacy: .public))")
        Task {
            if let location = await IPGeolocation.locate() {
                succeed(location, source: .network)
            } else if currentLocation != nil {
                isLoading = false // keep the last good location
            } else {
                fail("Couldn't find your location. Check your connection and try again.")
            }
        }
    }

    private func succeed(_ location: CLLocation, source: Source) {
        timeoutTask?.cancel()
        currentLocation = location
        self.source = source
        lastFix = Date()
        errorMessage = nil
        isLoading = false
        AppLogger.location.info("Location from \(source.rawValue, privacy: .public): \(location.coordinate.latitude, format: .fixed(precision: 3)), \(location.coordinate.longitude, format: .fixed(precision: 3))")
        Task { await resolvePlaceName(for: location) }
    }

    private func fail(_ message: String) {
        errorMessage = message
        isLoading = false
        AppLogger.location.error("\(message, privacy: .public)")
    }

    private func resolvePlaceName(for location: CLLocation) async {
        guard let request = MKReverseGeocodingRequest(location: location),
              let item = try? await request.mapItems.first else { return }
        let name = item.addressRepresentations?.cityName ?? item.name
        guard currentLocation === location else { return } // a newer fix arrived meanwhile
        placeName = name
        AppLogger.location.info("Place: \(name ?? "unknown", privacy: .public)")
    }
}

// MARK: - IP geolocation

/// Approximate (city-level) location from the device's public IP address.
/// Tries two free, keyless HTTPS providers in order.
enum IPGeolocation {
    private struct GeoJS: Decodable { let latitude: String; let longitude: String }
    private struct IPWhoIs: Decodable { let success: Bool; let latitude: Double?; let longitude: Double? }

    static func locate() async -> CLLocation? {
        if let geo: GeoJS = await fetch("https://get.geojs.io/v1/ip/geo.json"),
           let lat = Double(geo.latitude), let lon = Double(geo.longitude) {
            return CLLocation(latitude: lat, longitude: lon)
        }
        if let who: IPWhoIs = await fetch("https://ipwho.is/"), who.success,
           let lat = who.latitude, let lon = who.longitude {
            return CLLocation(latitude: lat, longitude: lon)
        }
        return nil
    }

    private static func fetch<T: Decodable>(_ urlString: String) async -> T? {
        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (try? NetworkError.validate(response)) != nil else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
