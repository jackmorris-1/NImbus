//
//  WeatherVibe.swift
//  Weatherific
//
//  Reads an hour of weather and describes how it *feels*: what the sky is doing,
//  how warm it feels, what part of the day it is, and whether it's windy. That
//  feeling becomes the phrases we search Spotify playlists for — people already
//  curate "rainy evening" or "crisp autumn day" playlists far better than any
//  genre tag can.
//

import Foundation

nonisolated struct WeatherVibe: Equatable, Sendable {
    enum Period: String { case morning, afternoon, evening, night }
    enum Feel: String { case freezing, cold, cool, mild, warm, hot }

    let sky: WMOWeatherCode.Sky
    let feel: Feel
    let period: Period
    let isWindy: Bool

    init(sky: WMOWeatherCode.Sky, feel: Feel, period: Period, isWindy: Bool) {
        self.sky = sky
        self.feel = feel
        self.period = period
        self.isWindy = isWindy
    }

    init(weather: HourlyWeatherPoint, calendar: Calendar = .current) {
        sky = Self.sky(for: weather)
        feel = Self.feel(forApparentTemperature: weather.apparentTemperature)
        period = Self.period(hour: calendar.component(.hour, from: weather.time), isDay: weather.isDay)
        isWindy = weather.windGusts10m >= 40 || weather.windSpeed10m >= 30
    }

    /// Identity of the vibe. Recommendations only reload when this changes,
    /// so the songs stay put hour to hour unless the weather really shifts.
    var key: String { "\(sky)-\(feel.rawValue)-\(period.rawValue)\(isWindy ? "-windy" : "")" }

    // MARK: - Classification

    /// Starts from the WMO code, then corrects it with the raw measurements,
    /// which are often more telling than the summary code.
    private static func sky(for weather: HourlyWeatherPoint) -> WMOWeatherCode.Sky {
        let sky = weather.weatherCondition.sky
        let isDryCode = sky == .clear || sky == .partlyCloudy || sky == .overcast

        if (sky == .drizzle || sky == .rain) && weather.precipitation >= 4 { return .heavyRain }
        if isDryCode && weather.snowfall > 0.1 { return .snow }
        if isDryCode && weather.rain >= 0.3 { return .drizzle }
        if sky != .overcast && isDryCode && weather.visibility < 1_000 { return .fog }
        if sky != .overcast && isDryCode && weather.cloudCover >= 85 { return .overcast }
        return sky
    }

    /// Uses "feels like" temperature (°C), since that's what sets the mood.
    private static func feel(forApparentTemperature t: Double) -> Feel {
        switch t {
        case ..<0: return .freezing
        case ..<10: return .cold
        case ..<17: return .cool
        case ..<24: return .mild
        case ..<30: return .warm
        default: return .hot
        }
    }

    /// Clock hour, nudged by actual daylight: a dark 6 a.m. in winter still feels like night,
    /// a bright 9 p.m. in summer still feels like evening.
    private static func period(hour: Int, isDay: Bool) -> Period {
        let period: Period
        switch hour {
        case 5..<11: period = .morning
        case 11..<17: period = .afternoon
        case 17..<21: period = .evening
        default: period = .night
        }
        if !isDay && period == .morning { return .night }
        if isDay && period == .night { return .evening }
        return period
    }

    // MARK: - Energy & mood

    private var isDark: Bool { period == .night }

    /// 0 (slow, introspective) … 1 (bright, upbeat).
    var energy: Double {
        let base: Double
        switch sky {
        case .clear: base = 0.7
        case .partlyCloudy: base = 0.6
        case .overcast: base = 0.4
        case .drizzle: base = 0.35
        case .rain: base = 0.3
        case .heavyRain, .fog: base = 0.25
        case .snow: base = 0.3
        case .storm: base = 0.55   // dramatic rather than calm
        }
        let warmth: Double
        switch feel {
        case .hot: warmth = 0.15
        case .warm: warmth = 0.1
        case .mild: warmth = 0
        case .cool: warmth = -0.05
        case .cold, .freezing: warmth = -0.1
        }
        let time: Double
        switch period {
        case .morning: time = 0
        case .afternoon: time = 0.1
        case .evening: time = -0.05
        case .night: time = -0.15
        }
        return min(1, max(0, base + warmth + time + (isWindy ? 0.05 : 0)))
    }

    /// Short human description, e.g. "Rainy evening · mellow & cozy".
    var mood: String {
        let skyWord: String
        switch sky {
        case .clear: skyWord = isDark ? "Clear" : "Sunny"
        case .partlyCloudy: skyWord = "Partly cloudy"
        case .overcast: skyWord = "Grey"
        case .fog: skyWord = "Foggy"
        case .drizzle: skyWord = "Drizzly"
        case .rain: skyWord = "Rainy"
        case .heavyRain: skyWord = "Pouring"
        case .snow: skyWord = "Snowy"
        case .storm: skyWord = "Stormy"
        }
        let feeling: String
        switch energy {
        case ..<0.3: feeling = "slow & reflective"
        case ..<0.45: feeling = "mellow & cozy"
        case ..<0.6: feeling = "easygoing"
        case ..<0.75: feeling = "bright & upbeat"
        default: feeling = "high energy"
        }
        return "\(skyWord) \(period.rawValue) · \(feeling)"
    }

    // MARK: - Search phrases

    /// Playlist searches, most specific first. Each one describes the moment the
    /// way a person would title a playlist for it.
    var searchPhrases: [String] {
        var phrases: [String]
        switch sky {
        case .storm:
            phrases = [isDark ? "stormy night" : "thunderstorm", "thunderstorm songs", "dark moody"]
        case .heavyRain:
            phrases = [isDark ? "rainy night" : "rainy day", "heavy rain moody", "melancholy indie"]
        case .rain, .drizzle:
            phrases = [
                "rainy \(period.rawValue)",
                feel == .warm || feel == .hot ? "summer rain" : "cozy rainy day",
                sky == .drizzle ? "soft indie" : "rainy day jazz"
            ]
        case .snow:
            phrases = [isDark ? "snowy night" : "snow day", "cozy winter", "winter acoustic"]
        case .fog:
            phrases = [isDark ? "foggy night" : "foggy morning", "misty", "dreamy ethereal"]
        case .overcast:
            phrases = [
                isDark ? "late night chill" : "cloudy day",
                feel <= .cool ? "grey autumn day" : "mellow indie",
                "overcast"
            ]
        case .clear, .partlyCloudy:
            phrases = isDark ? nightPhrases : dayPhrases
        }
        if isWindy {
            phrases.insert("windy day", at: 1)
        }
        return phrases
    }

    private var nightPhrases: [String] {
        switch feel {
        case .hot, .warm: return ["summer night", "night drive", "late night vibes"]
        case .mild, .cool: return ["night drive", "late night chill", "starry night"]
        case .cold, .freezing: return ["winter night", "cozy night in", "late night acoustic"]
        }
    }

    private var dayPhrases: [String] {
        let golden = period == .evening
        switch feel {
        case .hot:
            return [golden ? "summer sunset" : "hot summer day", "summer hits", "pool party"]
        case .warm:
            return [golden ? "golden hour" : "sunny \(period.rawValue)", "summer afternoon", "good vibes"]
        case .mild:
            return [golden ? "golden hour" : "sunny \(period.rawValue)", "feel good indie", "spring day"]
        case .cool:
            return [golden ? "autumn evening" : "crisp autumn day", "sunny fall day", "fall acoustic"]
        case .cold:
            return [period == .morning ? "winter morning" : "crisp winter day", "winter sunshine", "feel good acoustic"]
        case .freezing:
            return ["winter sun", "cold winter day", "cozy winter"]
        }
    }

    /// Genre searches used only if playlist search comes back empty.
    /// Limited to genres whose `genre:` search reliably returns well-known songs.
    var fallbackGenres: [String] {
        switch energy {
        case ..<0.4: return ["indie folk", "jazz", "folk"]
        case ..<0.65: return ["indie pop", "soul", "r&b"]
        default: return ["pop", "dance pop", "indie"]
        }
    }
}

extension WeatherVibe.Feel: Comparable {
    private var order: Int {
        switch self {
        case .freezing: return 0
        case .cold: return 1
        case .cool: return 2
        case .mild: return 3
        case .warm: return 4
        case .hot: return 5
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.order < rhs.order }
}
