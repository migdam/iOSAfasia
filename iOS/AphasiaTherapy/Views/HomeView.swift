//
//  HomeView.swift
//  AphasiaTherapy
//
//  Home screen. What to do now comes first: finish what was started, or do the daily
//  practice.
//

import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @EnvironmentObject private var apiClient: APIClient
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    @StateObject private var results = ProgressModel()
    @StateObject private var clock = DayClock()
    @State private var draft: SessionDraft?
    @State private var daily: TherapySession?
    @State private var isDailyDone = false
    @State private var activeSession: ActiveSession?

    /// Shows the list of all exercises.
    let onBrowse: () -> Void

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    greeting
                    if let draft { resumeCard(draft) }
                    if let daily, daily.id != draft?.engine.session.id { dailyCard(daily) }

                    Button(action: onBrowse) {
                        Label(phrases.text("browse_sessions"), systemImage: "list.bullet.rectangle")
                    }
                    .buttonStyle(.secondary)
                    .accessibilityIdentifier("browse")

                    ProgressStatusNote(results: results)
                    if let progress = results.progress, progress.completedSessions > 0 {
                        ProgressSummary(progress: progress)
                        recentSessions(progress)
                    }
                }
                .padding(16)
                .readableWidth()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(phrases.text("app_name"))
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { await reload() }
        }
        .task(id: Moment(day: clock.today, language: localizationManager.currentLanguage)) { await reload() }
        .session($activeSession) { Task { await reload() } }
    }

    /// What the daily practice depends on, apart from what has been practiced.
    private struct Moment: Equatable {
        let day: Date
        let language: Language
    }

    private func reload() async {
        let language = localizationManager.currentLanguage.rawValue
        let profile = PracticeStore.shared.profile
        draft = SessionDraftStore.shared.latest()
        daily = PracticePlanner.dailySession(language: language, profile: profile)
        isDailyDone = profile.isDailyPracticeDone(now: Date())
        await results.load(using: authManager, apiClient)
    }

    // MARK: - Parts

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(authManager.currentUser.map { "\(phrases.text("welcome")), \($0.name)" } ?? phrases.text("welcome"))
                .textStyle(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(theme.text)
            Text(clock.today, format: .dateTime.weekday(.wide).day().month(.wide))
                .textStyle(.title3)
                .foregroundColor(theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func resumeCard(_ draft: SessionDraft) -> some View {
        let session = draft.engine.session
        let position = min(draft.engine.responses.count + 1, session.exercises.count)
        return VStack(alignment: .leading, spacing: 12) {
            title("continue_session", icon: "arrow.uturn.forward.circle.fill", color: theme.accent)
            Text("\(session.name) · " + phrases.fill(
                "question_progress", ["current": "\(position)", "total": "\(session.exercises.count)"]
            ))
            .textStyle(.body)
            .foregroundColor(theme.text)
            Button(phrases.text("continue")) { activeSession = ActiveSession(resuming: draft) }
                .buttonStyle(.primary)
                .accessibilityIdentifier("resume")
        }
        .card(tint: \.accent)
    }

    private func dailyCard(_ session: TherapySession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            title("daily_practice", icon: isDailyDone ? "checkmark.circle.fill" : "calendar",
                  color: isDailyDone ? theme.success : theme.accent)
            Text(phrases.text(isDailyDone ? "daily_practice_done" : "daily_practice_desc"))
                .textStyle(.body)
                .foregroundColor(theme.text)
            Text("\(phrases.counted(session.exercises.count, "exercise")) · \(phrases.counted(session.estimatedDuration, "minute"))")
                .textStyle(.subheadline)
                .foregroundColor(theme.secondaryText)

            // One clear next step: the main button belongs to an unfinished session.
            let start = Button(phrases.text(isDailyDone ? "practice_more" : "start")) {
                // A new one would replace the one that was started and not finished.
                let unfinished = SessionDraftStore.shared.draft(sessionId: session.id)
                activeSession = unfinished.map(ActiveSession.init(resuming:)) ?? ActiveSession(starting: session)
            }
            .accessibilityIdentifier("start-daily")
            if isDailyDone || draft != nil {
                start.buttonStyle(.secondary)
            } else {
                start.buttonStyle(.primary)
            }
        }
        .card()
    }

    private func title(_ key: String, icon: String, color: Color) -> some View {
        Label {
            Text(localizationManager.localize(key))
                .textStyle(.title2)
                .fontWeight(.bold)
                .foregroundColor(theme.text)
        } icon: {
            Image(systemName: icon)
                .textStyle(.title2)
                .foregroundColor(color)
        }
    }

    private func recentSessions(_ progress: UserProgress) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(phrases.text("recent_sessions"))
                .textStyle(.title3)
                .fontWeight(.semibold)
                .foregroundColor(theme.text)
            ForEach(progress.sessionHistory.prefix(3)) { SessionHistoryRow(session: $0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Shared with the progress screen

/// Says why the results may be incomplete.
struct ProgressStatusNote: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme
    @ObservedObject var results: ProgressModel

    var body: some View {
        if results.status != .upToDate || results.waitingCount > 0 {
            VStack(alignment: .leading, spacing: 4) {
                switch results.status {
                case .offline: Text(localizationManager.localize("offline_note"))
                case .loginNeeded: Text(localizationManager.localize("login_again"))
                case .upToDate: EmptyView()
                }
                if results.waitingCount > 0 {
                    Text(localizationManager.phrasebook.fill(
                        "waiting_to_send",
                        ["count": localizationManager.phrasebook.counted(results.waitingCount, "session")]
                    ))
                }
            }
            .textStyle(.body)
            .foregroundColor(theme.warning)
            .card(tint: \.warning)
        }
    }
}

struct ProgressSummary: View {
    @EnvironmentObject private var localizationManager: LocalizationManager

    let progress: UserProgress

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
            StatCard(title: localizationManager.localize("current_streak"), value: "\(progress.streak)",
                     icon: "flame.fill", color: \.warning)
            StatCard(title: localizationManager.localize("average_score"), value: "\(Int(progress.averageScore.rounded()))%",
                     icon: "star.fill", color: \.accent)
            StatCard(title: localizationManager.localize("total_sessions"), value: "\(progress.completedSessions)",
                     icon: "checkmark.circle.fill", color: \.success)
            StatCard(title: localizationManager.localize("time_spent"), value: Self.duration(progress.totalTimeSpent),
                     icon: "clock.fill", color: \.accent)
        }
    }

    static func duration(_ seconds: Int) -> String {
        guard seconds >= 60 else { return "\(seconds) s" }
        let minutes = seconds / 60
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }
}

struct StatCard: View {
    @Environment(\.theme) private var theme

    let title: String
    let value: String
    let icon: String
    let color: KeyPath<Palette, RGB>

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .textStyle(.title2)
                .foregroundColor(Color(theme.palette[keyPath: color]))
                .accessibilityHidden(true)
            Text(value)
                .textStyle(.title)
                .fontWeight(.bold)
                .foregroundColor(theme.text)
            Text(title)
                .textStyle(.subheadline)
                .foregroundColor(theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .card()
    }
}

struct SessionHistoryRow: View {
    @Environment(\.theme) private var theme

    let session: SessionHistory

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.sessionName)
                    .textStyle(.headline)
                    .foregroundColor(theme.text)
                Text(session.completedAt, format: .dateTime.day().month(.wide).hour().minute())
                    .textStyle(.subheadline)
                    .foregroundColor(theme.secondaryText)
            }
            Spacer()
            Text("\(Int(session.score.rounded()))%")
                .textStyle(.title2)
                .fontWeight(.bold)
                .foregroundColor(theme.text)
        }
        .accessibilityElement(children: .combine)
        .card()
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView(onBrowse: {})
            .environmentObject(AuthenticationManager())
            .environmentObject(APIClient())
            .environmentObject(LocalizationManager())
            .environmentObject(SettingsStore.shared)
    }
}
