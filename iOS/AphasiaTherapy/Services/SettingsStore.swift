//
//  SettingsStore.swift
//  AphasiaTherapy
//
//  Makes the settings available to views and services, and saves every change
//

import Combine
import Foundation

final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    @Published var preferences: AppPreferences {
        didSet {
            if preferences != oldValue { preferences.save() }
        }
    }

    private init() {
        preferences = AppPreferences.load()
    }
}
