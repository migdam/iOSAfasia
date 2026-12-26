//
//  AphasiaTherapyApp.swift
//  AphasiaTherapy
//
//  Aphasia speech therapy for iPhone, iPad and Mac
//

import SwiftUI
import os

// TEMPORARY: finds out what blocks the app on its first start.
let hangLog = Logger(subsystem: "com.aphasiatherapy.hang", category: "hang")
let hangStart = Date()

func timed<T>(_ name: String, _ work: () -> T) -> T {
    let start = Date()
    hangLog.notice("BEGIN \(name, privacy: .public) at \(start.timeIntervalSince(hangStart), privacy: .public) main=\(Thread.isMainThread, privacy: .public)")
    let result = work()
    hangLog.notice("END \(name, privacy: .public) after \(Date().timeIntervalSince(start), privacy: .public) s main=\(Thread.isMainThread, privacy: .public)")
    return result
}

func watchMainThread() {
    Thread.detachNewThread {
        while true {
            let sent = Date()
            let answered = DispatchSemaphore(value: 0)
            DispatchQueue.main.async { answered.signal() }
            answered.wait()
            let delay = Date().timeIntervalSince(sent)
            if delay > 0.4 { hangLog.notice("MAIN BLOCKED \(delay, privacy: .public) s until \(Date().timeIntervalSince(hangStart), privacy: .public)") }
            Thread.sleep(forTimeInterval: 0.2)
        }
    }
}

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
        watchMainThread()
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
