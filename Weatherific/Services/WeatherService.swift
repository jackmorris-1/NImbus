//
//  WeatherService.swift
//  Weatherific
//

import Foundation

protocol WeatherServiceProtocol: Sendable {
    func getHourlyForecast(latitude: Double, longitude: Double) async throws -> WeatherForecast
}

/// Hourly forecast from Open-Meteo (free, no API key).
struct OpenMeteoService: WeatherServiceProtocol {
    var session: URLSession = .shared

    func getHourlyForecast(latitude: Double, longitude: Double) async throws -> WeatherForecast {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "hourly", value: WeatherForecast.hourlyVariables.joined(separator: ",")),
            URLQueryItem(name: "timezone", value: "auto"),
            // Unix timestamps are absolute, so no time-zone guessing when parsing.
            URLQueryItem(name: "timeformat", value: "unixtime")
        ]
        guard let url = components?.url else { throw NetworkError.badURL }

        let (data, response) = try await session.data(from: url)
        try NetworkError.validate(response)

        do {
            return try JSONDecoder().decode(WeatherForecast.self, from: data)
        } catch {
            throw NetworkError.decodingError(error.localizedDescription)
        }
    }
}
