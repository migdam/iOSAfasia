//
//  AphasiaTherapyApp.swift
//  AphasiaTherapy
//
//  Aphasia speech therapy for iPhone, iPad and Mac
//

import SwiftUI

@main
struct AphasiaTherapyApp: App {
    @StateObject private var authManager: AuthenticationManager
    @StateObject private var apiClient = APIClient()
    @StateObject private var localizationManager = LocalizationManager()
    @StateObject private var settings = SettingsStore.shared

    init() {
        #if DEBUG
        Self.prepareForInterfaceTests()
        #endif
        SpeechService.warmUp()
        _authManager = StateObject(wrappedValue: AuthenticationManager())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .modifier(AppAppearance(settings: settings))
                .environment(\.locale, localizationManager.locale)
                .environmentObject(authManager)
                .environmentObject(apiClient)
                .environmentObject(localizationManager)
                .environmentObject(settings)
        }
    }

    #if DEBUG
    /// Interface tests can ask for a clean start and for settings given as JSON.
    private static func prepareForInterfaceTests() {
        let environment = ProcessInfo.processInfo.environment
        if environment["UITEST_RESET"] == "1" {
            KeychainService().clearAll()
            if let domain = Bundle.main.bundleIdentifier {
                UserDefaults.standard.removePersistentDomain(forName: domain)
            }
        }
        if let preferences = environment["UITEST_PREFERENCES"] {
            UserDefaults.standard.set(Data(preferences.utf8), forKey: AppPreferences.storageKey)
        }
    }
    #endif
}
