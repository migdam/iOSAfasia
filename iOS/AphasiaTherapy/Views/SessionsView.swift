//
//  SessionsView.swift
//  AphasiaTherapy
//
//  View for browsing and starting therapy sessions
//

import SwiftUI

struct SessionsView: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @EnvironmentObject private var apiClient: APIClient
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    @State private var sessions: [TherapySession] = []
    @State private var selectedType: SessionType?
    @State private var selectedDifficulty: Difficulty?
    @State private var searchText = ""
    @State private var activeSession: ActiveSession?

    private var phrases: Phrasebook { localizationManager.phrasebook }
    private var language: String { localizationManager.currentLanguage.rawValue }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if SampleContent.contentLanguage(for: language) != language {
                        Text(phrases.text("content_language_note"))
                            .textStyle(.body)
                            .foregroundColor(theme.text)
                            .card(tint: \.accent)
                    }
                    filters
                    if filteredSessions.isEmpty {
                        Label(phrases.text("no_sessions_found"), systemImage: "tray")
                            .textStyle(.title3)
                            .foregroundColor(theme.secondaryText)
                            .padding(.top, 40)
                    }
                    LazyVStack(spacing: 12) {
                        ForEach(filteredSessions) { session in
                            Button {
                                activeSession = ActiveSession(starting: session)
                            } label: {
                                SessionCard(session: session)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("session-\(session.id)")
                        }
                    }
                }
                .padding(16)
                .readableWidth()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(phrases.text("sessions"))
            .searchable(text: $searchText, prompt: phrases.text("search_sessions"))
            .refreshable { await loadSessions() }
        }
        .task(id: localizationManager.currentLanguage) { await loadSessions() }
        .session($activeSession)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            FilterRow(
                options: SessionType.allCases.filter { type in sessions.contains { $0.type == type } },
                title: { phrases.text($0?.localizationKey ?? "all") },
                selection: $selectedType
            )
            FilterRow(
                options: Difficulty.allCases,
                title: { phrases.text($0?.localizationKey ?? "all") },
                selection: $selectedDifficulty
            )
        }
    }

    private var filteredSessions: [TherapySession] {
        sessions.filter { session in
            (selectedType == nil || session.type == selectedType)
                && (selectedDifficulty == nil || session.difficulty == selectedDifficulty)
                && (searchText.isEmpty
                    || session.name.localizedCaseInsensitiveContains(searchText)
                    || session.description.localizedCaseInsensitiveContains(searchText))
        }
    }

    private func loadSessions() async {
        // The built-in exercises are always there, with or without a connection.
        let builtIn = SampleContent.sessions(language: language)
        if sessions.first?.language != builtIn.first?.language || authManager.authToken == nil { sessions = builtIn }
        guard let token = authManager.authToken else { return }
        do {
            sessions = try await apiClient.getTherapySessions(token: token, language: language) + builtIn
        } catch {
            print("Error loading sessions: \(error)")
        }
    }
}

// MARK: - Session Card

struct SessionCard: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let session: TherapySession

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: session.type.icon)
                .textStyle(.title2)
                .foregroundColor(theme.accent)
                .frame(width: 48, height: 48)
                .background(RoundedRectangle(cornerRadius: 12).fill(theme.tint(\.accent)))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(session.name)
                    .textStyle(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.text)
                Text(session.description)
                    .textStyle(.body)
                    .foregroundColor(theme.text)
                Text([
                    phrases.text(session.type.localizationKey),
                    phrases.text(session.difficulty.localizationKey),
                    phrases.counted(session.exercises.count, "exercise")
                ].joined(separator: " · "))
                    .textStyle(.subheadline)
                    .foregroundColor(theme.secondaryText)
            }
            .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
        .card()
        .contentShape(Rectangle())
    }
}

// MARK: - Filters

/// A row of choices, starting with "All".
private struct FilterRow<Option: Hashable>: View {
    @Environment(\.theme) private var theme

    let options: [Option]
    let title: (Option?) -> String
    @Binding var selection: Option?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(nil)
                ForEach(options, id: \.self) { chip($0) }
            }
            .padding(1)
        }
    }

    private func chip(_ option: Option?) -> some View {
        let isSelected = selection == option
        return Button {
            selection = option
        } label: {
            Text(title(option))
                .textStyle(.body)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundColor(isSelected ? theme.onAccent : theme.text)
                // Narrow enough for all levels to fit on a phone.
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Capsule().fill(isSelected ? theme.accent : theme.card))
                .overlay(Capsule().stroke(isSelected ? theme.accent : theme.border, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct SessionsView_Previews: PreviewProvider {
    static var previews: some View {
        SessionsView()
            .environmentObject(AuthenticationManager())
            .environmentObject(APIClient())
            .environmentObject(LocalizationManager())
            .environmentObject(SettingsStore.shared)
    }
}
