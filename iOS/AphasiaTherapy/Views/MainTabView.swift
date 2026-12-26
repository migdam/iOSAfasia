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
    @State private var generation = 0

    /// TEMPORARY: compares ways to make the tabs in the title bar of a Mac follow.
    private func browse() {
        switch ProcessInfo.processInfo.environment["UITEST_TABS"] {
        case "later": DispatchQueue.main.async { selectedTab = .sessions }
        case "rebuild": selectedTab = .sessions; generation += 1
        case "rebuild later": selectedTab = .sessions; DispatchQueue.main.async { generation += 1 }
        default: selectedTab = .sessions
        }
    }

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
