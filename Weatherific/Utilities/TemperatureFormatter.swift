//
//  TemperatureFormatter.swift
//  Weatherific
//

import Foundation

enum TemperatureFormatter {
    static func celsiusToFahrenheit(_ celsius: Double) -> Double {
        celsius * 9 / 5 + 32
    }
}
