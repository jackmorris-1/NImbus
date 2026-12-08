//
//  WeatherForecast.swift
//  Weatherific
//

import Foundation

/// One hour of weather. Units follow Open-Meteo defaults:
/// °C, mm (rain/precipitation), cm (snowfall), km/h (wind), m (visibility), hPa (pressure).
nonisolated struct HourlyWeatherPoint: Identifiable, Equatable, Sendable {
    let time: Date
    let temperature: Double
    let apparentTemperature: Double
    let wmoCode: Int
    let isDay: Bool
    let precipitation: Double
    let rain: Double
    let snowfall: Double
    let precipitationProbability: Int
    let relativeHumidity: Int
    let cloudCover: Int
    let cloudCoverLow: Int
    let visibility: Double
    let pressureMsl: Double
    let windSpeed10m: Double
    let windGusts10m: Double
    let windDirection10m: Int
    let uvIndex: Double

    var id: Date { time }

    var weatherCondition: WMOWeatherCode { WMOWeatherCode.from(code: wmoCode) }
}

/// Hourly forecast decoded from Open-Meteo's parallel-array format.
nonisolated struct WeatherForecast: Decodable, Equatable, Sendable {
    let hourlyData: [HourlyWeatherPoint]
    /// The forecast location's offset from UTC (it may differ from the device's time zone).
    let utcOffsetSeconds: Int

    init(hourlyData: [HourlyWeatherPoint], utcOffsetSeconds: Int = TimeZone.current.secondsFromGMT()) {
        self.hourlyData = hourlyData
        self.utcOffsetSeconds = utcOffsetSeconds
    }

    var timeZone: TimeZone { TimeZone(secondsFromGMT: utcOffsetSeconds) ?? .current }

    /// Hourly variables requested from Open-Meteo; keep in sync with `Hourly`.
    static let hourlyVariables = [
        "temperature_2m", "apparent_temperature", "weather_code", "is_day",
        "precipitation", "rain", "snowfall", "precipitation_probability",
        "relative_humidity_2m", "cloud_cover", "cloud_cover_low", "visibility",
        "pressure_msl", "wind_speed_10m", "wind_gusts_10m", "wind_direction_10m", "uv_index"
    ]

    /// Raw payload (requested with `timeformat=unixtime`).
    private struct Hourly: Decodable {
        let time: [TimeInterval]
        let temperature2m: [Double?]
        let apparentTemperature: [Double?]
        let weatherCode: [Int?]
        let isDay: [Int?]
        let precipitation: [Double?]
        let rain: [Double?]
        let snowfall: [Double?]
        let precipitationProbability: [Int?]
        let relativeHumidity2m: [Int?]
        let cloudCover: [Int?]
        let cloudCoverLow: [Int?]
        let visibility: [Double?]
        let pressureMsl: [Double?]
        let windSpeed10m: [Double?]
        let windGusts10m: [Double?]
        let windDirection10m: [Int?]
        let uvIndex: [Double?]

        private enum CodingKeys: String, CodingKey {
            case time, precipitation, rain, snowfall, visibility
            case temperature2m = "temperature_2m"
            case apparentTemperature = "apparent_temperature"
            case weatherCode = "weather_code"
            case isDay = "is_day"
            case precipitationProbability = "precipitation_probability"
            case relativeHumidity2m = "relative_humidity_2m"
            case cloudCover = "cloud_cover"
            case cloudCoverLow = "cloud_cover_low"
            case pressureMsl = "pressure_msl"
            case windSpeed10m = "wind_speed_10m"
            case windGusts10m = "wind_gusts_10m"
            case windDirection10m = "wind_direction_10m"
            case uvIndex = "uv_index"
        }
    }

    private enum CodingKeys: String, CodingKey {
        case hourly
        case utcOffsetSeconds = "utc_offset_seconds"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let h = try container.decode(Hourly.self, forKey: .hourly)
        utcOffsetSeconds = (try? container.decode(Int.self, forKey: .utcOffsetSeconds)) ?? TimeZone.current.secondsFromGMT()

        // Missing values (nil or short arrays) fall back to neutral defaults;
        // hours without temperature or condition are dropped.
        func at<T>(_ values: [T?], _ i: Int) -> T? { i < values.count ? values[i] : nil }

        hourlyData = h.time.indices.compactMap { i in
            guard let temperature = at(h.temperature2m, i),
                  let code = at(h.weatherCode, i) else { return nil }
            return HourlyWeatherPoint(
                time: Date(timeIntervalSince1970: h.time[i]),
                temperature: temperature,
                apparentTemperature: at(h.apparentTemperature, i) ?? temperature,
                wmoCode: code,
                isDay: (at(h.isDay, i) ?? 1) == 1,
                precipitation: at(h.precipitation, i) ?? 0,
                rain: at(h.rain, i) ?? 0,
                snowfall: at(h.snowfall, i) ?? 0,
                precipitationProbability: at(h.precipitationProbability, i) ?? 0,
                relativeHumidity: at(h.relativeHumidity2m, i) ?? 50,
                cloudCover: at(h.cloudCover, i) ?? 0,
                cloudCoverLow: at(h.cloudCoverLow, i) ?? 0,
                visibility: at(h.visibility, i) ?? 10_000,
                pressureMsl: at(h.pressureMsl, i) ?? 1013.25,
                windSpeed10m: at(h.windSpeed10m, i) ?? 0,
                windGusts10m: at(h.windGusts10m, i) ?? 0,
                windDirection10m: at(h.windDirection10m, i) ?? 0,
                uvIndex: at(h.uvIndex, i) ?? 0
            )
        }
    }
}

// MARK: - Preview data

extension HourlyWeatherPoint {
    /// Sample hour for SwiftUI previews.
    static func sample(
        wmoCode: Int = 0,
        temperature: Double = 20,
        isDay: Bool = true,
        time: Date = Date()
    ) -> HourlyWeatherPoint {
        HourlyWeatherPoint(
            time: time,
            temperature: temperature,
            apparentTemperature: temperature,
            wmoCode: wmoCode,
            isDay: isDay,
            precipitation: 0,
            rain: 0,
            snowfall: 0,
            precipitationProbability: 0,
            relativeHumidity: 55,
            cloudCover: 20,
            cloudCoverLow: 10,
            visibility: 10_000,
            pressureMsl: 1013,
            windSpeed10m: 8,
            windGusts10m: 15,
            windDirection10m: 180,
            uvIndex: 5
        )
    }
}
