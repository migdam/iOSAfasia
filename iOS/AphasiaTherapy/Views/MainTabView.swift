//
//  MainTabView.swift
//  AphasiaTherapy
//
//  Main tab navigation for the app
//

import SwiftUI

struct MainTabView: View {
    enum Tab { case home, sessions, progress, settings }

    @EnvironmentObject private var localizationManager: LocalizationManager
    @State private var selectedTab = Tab.home
    /// Another number builds the tabs anew.
    @State private var generation = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(onBrowse: browse)
                .tabItem { Label(localizationManager.localize("home"), systemImage: "house.fill") }
                .tag(Tab.home)

            SessionsView()
                .tabItem { Label(localizationManager.localize("sessions"), systemImage: "list.bullet.rectangle") }
                .tag(Tab.sessions)

            ProgressDashboardView()
                .tabItem { Label(localizationManager.localize("progress"), systemImage: "chart.line.uptrend.xyaxis") }
                .tag(Tab.progress)

            SettingsView()
                .tabItem { Label(localizationManager.localize("profile"), systemImage: "gearshape.fill") }
                .tag(Tab.settings)
        }
        .id(generation)
    }

    private func browse() {
        selectedTab = .sessions
        #if targetEnvironment(macCatalyst)
        // The tabs in the title bar only follow a click. Without this they would go on
        // showing "Home" as the selected one.
        generation += 1
        #endif
    }
}

struct MainTabView_Previews: PreviewProvider {
    static var previews: some View {
        MainTabView()
            .environmentObject(AuthenticationManager())
            .environmentObject(APIClient())
            .environmentObject(LocalizationManager())
            .environmentObject(SettingsStore.shared)
    }
}
