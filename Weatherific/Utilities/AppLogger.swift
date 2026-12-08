//
//  AppLogger.swift
//  Weatherific
//

import Foundation
import OSLog

/// Unified logging categories. View in Console.app or Xcode, filtered by subsystem.
enum AppLogger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.weatherific"

    static let location = Logger(subsystem: subsystem, category: "location")
    static let weather = Logger(subsystem: subsystem, category: "weather")
    static let music = Logger(subsystem: subsystem, category: "music")
    static let ui = Logger(subsystem: subsystem, category: "ui")

    static func journeyStart(_ journey: UserJourney) {
        ui.info("Journey started: \(journey.rawValue, privacy: .public)")
    }

    static func journeyStep(_ journey: UserJourney, step: String, metadata: [String: Any] = [:]) {
        let details = metadata.isEmpty ? "" : " | " + metadata.map { "\($0): \($1)" }.joined(separator: ", ")
        ui.debug("\(journey.rawValue, privacy: .public) → \(step, privacy: .public)\(details, privacy: .public)")
    }

    static func stateTransition(category: Logger, from: String, to: String, context: String = "") {
        let suffix = context.isEmpty ? "" : " [\(context)]"
        category.debug("State: \(from, privacy: .public) → \(to, privacy: .public)\(suffix, privacy: .public)")
    }
}

enum UserJourney: String {
    case appLaunch = "App Launch"
}
