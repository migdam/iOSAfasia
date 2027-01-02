//
//  APIError.swift
//  AphasiaTherapy
//
//  Errors reported by the backend client
//

import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)
    case unauthorized
    case decodingError(Error)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let statusCode):
            return "HTTP error: \(statusCode)"
        case .unauthorized:
            return "Unauthorized. Please log in again."
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        }
    }
}

extension APIError {
    /// Key of a text that explains a failed login or registration in plain words.
    static func messageKey(for error: Error, isRegistering: Bool) -> String {
        guard let error = error as? APIError else { return "error_connection" }
        switch error {
        case .unauthorized, .httpError(statusCode: 400..<500):
            return isRegistering ? "error_register" : "error_login"
        case .networkError:
            return "error_connection"
        default:
            return "error_general"
        }
    }
}
