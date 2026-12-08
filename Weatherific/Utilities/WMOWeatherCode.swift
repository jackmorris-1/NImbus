//
//  WMOWeatherCode.swift
//  Weatherific
//

import Foundation

/// WMO weather interpretation codes, as returned by Open-Meteo's `weather_code`.
nonisolated enum WMOWeatherCode: Int, CaseIterable {
    case clearSky = 0
    case mainlyClear = 1
    case partlyCloudy = 2
    case overcast = 3
    case fog = 45
    case depositingRimeFog = 48
    case drizzleLight = 51
    case drizzleModerate = 53
    case drizzleDense = 55
    case freezingDrizzleLight = 56
    case freezingDrizzleDense = 57
    case rainSlight = 61
    case rainModerate = 63
    case rainHeavy = 65
    case freezingRainLight = 66
    case freezingRainHeavy = 67
    case snowFallSlight = 71
    case snowFallModerate = 73
    case snowFallHeavy = 75
    case snowGrains = 77
    case rainShowersSlight = 80
    case rainShowersModerate = 81
    case rainShowersViolent = 82
    case snowShowersSlight = 85
    case snowShowersHeavy = 86
    case thunderstorm = 95
    case thunderstormSlightHail = 96
    case thunderstormHeavyHail = 99

    static func from(code: Int) -> WMOWeatherCode {
        WMOWeatherCode(rawValue: code) ?? .clearSky
    }

    /// Broad sky condition, ordered roughly from calmest to most intense.
    enum Sky {
        case clear, partlyCloudy, overcast, fog, drizzle, rain, heavyRain, snow, storm
    }

    var sky: Sky {
        switch self {
        case .clearSky, .mainlyClear: return .clear
        case .partlyCloudy: return .partlyCloudy
        case .overcast: return .overcast
        case .fog, .depositingRimeFog: return .fog
        case .drizzleLight, .drizzleModerate, .drizzleDense,
             .freezingDrizzleLight, .freezingDrizzleDense: return .drizzle
        case .rainSlight, .rainModerate, .freezingRainLight,
             .rainShowersSlight, .rainShowersModerate: return .rain
        case .rainHeavy, .freezingRainHeavy, .rainShowersViolent: return .heavyRain
        case .snowFallSlight, .snowFallModerate, .snowFallHeavy, .snowGrains,
             .snowShowersSlight, .snowShowersHeavy: return .snow
        case .thunderstorm, .thunderstormSlightHail, .thunderstormHeavyHail: return .storm
        }
    }

    var description: String {
        switch self {
        case .clearSky: return "Clear Sky"
        case .mainlyClear: return "Mainly Clear"
        case .partlyCloudy: return "Partly Cloudy"
        case .overcast: return "Overcast"
        case .fog: return "Fog"
        case .depositingRimeFog: return "Depositing Rime Fog"
        case .drizzleLight: return "Light Drizzle"
        case .drizzleModerate: return "Moderate Drizzle"
        case .drizzleDense: return "Dense Drizzle"
        case .freezingDrizzleLight: return "Light Freezing Drizzle"
        case .freezingDrizzleDense: return "Dense Freezing Drizzle"
        case .rainSlight: return "Light Rain"
        case .rainModerate: return "Moderate Rain"
        case .rainHeavy: return "Heavy Rain"
        case .freezingRainLight: return "Light Freezing Rain"
        case .freezingRainHeavy: return "Heavy Freezing Rain"
        case .snowFallSlight: return "Light Snow"
        case .snowFallModerate: return "Moderate Snow"
        case .snowFallHeavy: return "Heavy Snow"
        case .snowGrains: return "Snow Grains"
        case .rainShowersSlight: return "Light Rain Showers"
        case .rainShowersModerate: return "Rain Showers"
        case .rainShowersViolent: return "Heavy Rain Showers"
        case .snowShowersSlight: return "Light Snow Showers"
        case .snowShowersHeavy: return "Heavy Snow Showers"
        case .thunderstorm: return "Thunderstorm"
        case .thunderstormSlightHail: return "Thunderstorm with Light Hail"
        case .thunderstormHeavyHail: return "Thunderstorm with Heavy Hail"
        }
    }

    var advisory: String {
        switch self {
        case .clearSky, .mainlyClear:
            return "Perfect weather to be outdoors."
        case .partlyCloudy, .overcast:
            return "Mild conditions, comfortable for most activities."
        case .fog, .depositingRimeFog:
            return "Reduced visibility. Drive carefully."
        case .drizzleLight, .drizzleModerate, .rainSlight:
            return "Light rain. Consider a light jacket."
        case .drizzleDense, .rainModerate, .rainShowersSlight, .rainShowersModerate:
            return "Bring an umbrella."
        case .rainHeavy, .rainShowersViolent:
            return "Heavy rain. Stay indoors if possible."
        case .freezingDrizzleLight, .freezingDrizzleDense, .freezingRainLight, .freezingRainHeavy:
            return "Freezing conditions. Watch for ice."
        case .snowFallSlight, .snowFallModerate, .snowShowersSlight:
            return "Light snow. Dress warmly."
        case .snowFallHeavy, .snowShowersHeavy, .snowGrains:
            return "Heavy snow. Travel may be difficult."
        case .thunderstorm, .thunderstormSlightHail, .thunderstormHeavyHail:
            return "Severe weather. Stay safe indoors."
        }
    }
}
