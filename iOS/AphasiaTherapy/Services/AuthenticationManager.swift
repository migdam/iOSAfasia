//
//  AuthenticationManager.swift
//  AphasiaTherapy
//
//  Manages user authentication and session state
//

import Foundation
import SwiftUI

class AuthenticationManager: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentUser: User?
    @Published var authToken: String?
    @Published var isLoading = false
    /// Key of a text that explains what went wrong.
    @Published var errorKey: String?
    /// True when the user chose the no-login "practice" mode. Remembered, so the
    /// choice has to be made only once.
    @Published var isGuest = UserDefaults.standard.bool(forKey: AuthenticationManager.guestKey) {
        didSet { UserDefaults.standard.set(isGuest, forKey: Self.guestKey) }
    }

    private static let guestKey = "isGuest"

    private let apiClient: APIClient
    private let keychainService = KeychainService()

    init(apiClient: APIClient = APIClient()) {
        self.apiClient = apiClient
        checkAuthenticationStatus()
    }

    // MARK: - Authentication Status

    func checkAuthenticationStatus() {
        if let token = keychainService.getToken(),
           let userData = keychainService.getUserData() {
            ResultsOwner.change(to: userData.id)
            self.authToken = token
            self.currentUser = userData
            self.isAuthenticated = true
        } else {
            ResultsOwner.change(to: nil)
        }
    }

    // MARK: - Login

    @MainActor
    func login(email: String, password: String) async {
        isLoading = true
        errorKey = nil

        do {
            let response = try await apiClient.login(email: email, password: password)

            // Save to keychain
            keychainService.saveToken(response.accessToken)
            keychainService.saveUserData(response.user)
            ResultsOwner.change(to: response.user.id)

            // Update state
            self.authToken = response.accessToken
            self.currentUser = response.user
            self.isAuthenticated = true
        } catch {
            errorKey = APIError.messageKey(for: error, isRegistering: false)
        }

        isLoading = false
    }

    // MARK: - Register

    @MainActor
    func register(email: String, password: String, name: String, language: String) async {
        isLoading = true
        errorKey = nil

        do {
            let response = try await apiClient.register(
                email: email,
                password: password,
                name: name,
                language: language
            )

            // Save to keychain
            keychainService.saveToken(response.accessToken)
            keychainService.saveUserData(response.user)
            ResultsOwner.change(to: response.user.id)

            // Update state
            self.authToken = response.accessToken
            self.currentUser = response.user
            self.isAuthenticated = true
        } catch {
            errorKey = APIError.messageKey(for: error, isRegistering: true)
        }

        isLoading = false
    }

    // MARK: - Logout

    @MainActor
    func logout() {
        keychainService.clearAll()
        ResultsOwner.change(to: nil)
        authToken = nil
        currentUser = nil
        isAuthenticated = false
        isGuest = false
    }

    /// Enters a no-account practice session backed by built-in sample content.
    @MainActor
    func continueAsGuest() {
        errorKey = nil
        isGuest = true
    }

    // MARK: - Update Profile

    /// Returns whether the changes were saved.
    @MainActor
    func updateProfile(_ profile: UserProfile) async -> Bool {
        guard let token = authToken else { return false }

        isLoading = true
        defer { isLoading = false }

        do {
            let updatedProfile = try await apiClient.updateUserProfile(token: token, profile: profile)

            // Update current user with new data
            if var user = currentUser {
                user.name = updatedProfile.name
                user.email = updatedProfile.email
                user.preferredLanguage = updatedProfile.preferredLanguage
                user.updatedAt = Date()

                keychainService.saveUserData(user)
                self.currentUser = user
            }
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Keychain Service

class KeychainService {
    private let service = "com.aphasiatherapy.app"
    private let tokenKey = "authToken"
    private let userDataKey = "userData"

    func saveToken(_ token: String) {
        save(token, forKey: tokenKey)
    }

    func getToken() -> String? {
        return get(forKey: tokenKey)
    }

    func saveUserData(_ user: User) {
        if let encoded = try? JSONEncoder().encode(user) {
            save(String(data: encoded, encoding: .utf8) ?? "", forKey: userDataKey)
        }
    }

    func getUserData() -> User? {
        guard let jsonString = get(forKey: userDataKey),
              let data = jsonString.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(User.self, from: data)
    }

    func clearAll() {
        delete(forKey: tokenKey)
        delete(forKey: userDataKey)
    }

    // MARK: - Private Methods

    private func save(_ value: String, forKey key: String) {
        let data = Data(value.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data
        ]

        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    private func get(forKey key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess,
              let data = result as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    private func delete(forKey key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]

        SecItemDelete(query as CFDictionary)
    }
}
