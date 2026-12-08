//
//  WeatherViewModel.swift
//  Weatherific
//

import Foundation
import OSLog
import Observation

@Observable
final class WeatherViewModel {
    var isLoading = false
    var weatherData: WeatherForecast?
    var currentError: NetworkError?
    var currentHourIndex = 0

    private let service: WeatherServiceProtocol
    private var lastFetch: (date: Date, latitude: Double, longitude: Double)?
    /// Re-download the forecast after this long (Open-Meteo updates roughly hourly).
    private let staleAfter: TimeInterval = 30 * 60

    init(service: WeatherServiceProtocol) {
        self.service = service
    }

    /// Loads the forecast. When a forecast is already on screen it stays visible while
    /// the new one loads, and a failed refresh keeps the old one instead of showing an error.
    func fetchWeather(latitude: Double, longitude: Double) async {
        isLoading = true
        if weatherData == nil { currentError = nil }
        defer { isLoading = false }

        do {
            let forecast = try await service.getHourlyForecast(latitude: latitude, longitude: longitude)
            guard !forecast.hourlyData.isEmpty else {
                if weatherData == nil { currentError = .unknown("No weather data available for this location") }
                return
            }
            weatherData = forecast
            currentError = nil
            lastFetch = (Date(), latitude, longitude)
            currentHourIndex = Self.indexOfCurrentHour(in: forecast.hourlyData)
            AppLogger.weather.info("Loaded \(forecast.hourlyData.count) hours, current index \(self.currentHourIndex)")
        } catch {
            AppLogger.weather.error("Weather fetch failed: \(error.localizedDescription, privacy: .public)")
            if weatherData == nil {
                currentError = error as? NetworkError ?? .unknown(error.localizedDescription)
            }
        }
    }

    /// Refetch if the forecast is old or the location moved; otherwise just move to the current hour.
    func refreshIfNeeded(latitude: Double, longitude: Double) async {
        guard !isLoading else { return }
        let moved = lastFetch.map { abs($0.latitude - latitude) > 0.02 || abs($0.longitude - longitude) > 0.02 } ?? true
        let stale = lastFetch.map { Date().timeIntervalSince($0.date) > staleAfter } ?? true
        if moved || stale {
            await fetchWeather(latitude: latitude, longitude: longitude)
        } else {
            syncToCurrentHour()
        }
    }

    /// Keeps the display on the real current hour as time passes.
    func syncToCurrentHour() {
        guard let hours = weatherData?.hourlyData else { return }
        let index = Self.indexOfCurrentHour(in: hours)
        if index != currentHourIndex { currentHourIndex = index }
    }

    var currentHourData: HourlyWeatherPoint? {
        guard let hours = weatherData?.hourlyData, hours.indices.contains(currentHourIndex) else { return nil }
        return hours[currentHourIndex]
    }

    func nextHour() {
        guard let count = weatherData?.hourlyData.count, currentHourIndex < count - 1 else { return }
        currentHourIndex += 1
    }

    func previousHour() {
        guard currentHourIndex > 0 else { return }
        currentHourIndex -= 1
    }

    /// Index of the hour we're currently in (the latest hour that has started).
    private static func indexOfCurrentHour(in hours: [HourlyWeatherPoint], now: Date = Date()) -> Int {
        hours.lastIndex { $0.time <= now } ?? 0
    }
}
