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

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(onBrowse: { selectedTab = .sessions })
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
