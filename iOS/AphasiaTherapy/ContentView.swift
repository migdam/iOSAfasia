//
//  ContentView.swift
//  AphasiaTherapy
//
//  Shows the app, or the way into it
//

import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var authManager: AuthenticationManager

    var body: some View {
        Group {
            if authManager.isAuthenticated || authManager.isGuest {
                MainTabView()
            } else {
                AuthenticationView()
            }
        }
        #if targetEnvironment(macCatalyst)
        .onAppear(perform: Self.limitWindowSize)
        #endif
    }

    #if targetEnvironment(macCatalyst)
    /// Below this size the buttons of an exercise no longer fit.
    private static func limitWindowSize() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.sizeRestrictions?.minimumSize = CGSize(width: 480, height: 720)
        }
    }
    #endif
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(AuthenticationManager())
            .environmentObject(APIClient())
            .environmentObject(LocalizationManager())
            .environmentObject(SettingsStore.shared)
    }
}
