//
//  NetworkError.swift
//  Weatherific
//

import Foundation

enum NetworkError: LocalizedError, Equatable {
    case badURL
    case httpStatus(Int)
    case decodingError(String)
    case unknown(String)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "The request URL could not be constructed correctly."
        case .httpStatus(let code):
            return "Server responded with error status code: \(code)."
        case .decodingError(let message):
            return "Failed to parse data structure. Details: \(message)"
        case .unknown(let message):
            return "An unexpected error occurred: \(message)"
        }
    }

    /// Throws unless the response is an HTTP 2xx.
    nonisolated static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.unknown("Invalid response type")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw NetworkError.httpStatus(http.statusCode)
        }
    }
}
