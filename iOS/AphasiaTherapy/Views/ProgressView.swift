//
//  ProgressView.swift
//  AphasiaTherapy
//
//  View for displaying user progress and statistics
//

import Charts
import SwiftUI

struct ProgressDashboardView: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @EnvironmentObject private var apiClient: APIClient
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    @StateObject private var results = ProgressModel()
    @State private var practice = PracticeProfile()
    @State private var selectedTimeRange = TimeRange.month

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    ProgressStatusNote(results: results)
                    if let progress = results.progress, progress.completedSessions > 0 || !practice.items.isEmpty {
                        ProgressSummary(progress: progress)
                        if !practice.items.isEmpty { words }
                        if !progress.sessionHistory.isEmpty {
                            chart(progress)
                            if !progress.performanceByType.isEmpty { performanceByType(progress) }
                            history(progress)
                        }
                    } else if results.progress != nil {
                        empty
                    } else {
                        ProgressView().padding(.top, 100)
                    }
                }
                .padding(16)
                .readableWidth()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(phrases.text("progress"))
            .refreshable { await reload() }
        }
        // Also when coming back to this tab after a session.
        .onAppear { Task { await reload() } }
    }

    private func reload() async {
        practice = PracticeStore.shared.profile
        await results.load(using: authManager, apiClient)
    }

    private var empty: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 60))
                .accessibilityHidden(true)
            Text(phrases.text("no_progress_yet"))
                .textStyle(.title3)
                .multilineTextAlignment(.center)
        }
        .foregroundColor(theme.secondaryText)
        .padding(.top, 80)
        .padding(.horizontal, 24)
    }

    /// How many words come back often, and how many are known.
    private var words: some View {
        HStack(spacing: 12) {
            StatCard(title: phrases.text("words_mastered"), value: "\(practice.masteredCount)",
                     icon: "checkmark.seal.fill", color: \.success)
            StatCard(title: phrases.text("words_in_practice"), value: "\(practice.inPracticeCount)",
                     icon: "arrow.triangle.2.circlepath", color: \.accent)
        }
    }

    private func chart(_ progress: UserProgress) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            heading("performance_chart")
            Picker(phrases.text("performance_chart"), selection: $selectedTimeRange) {
                ForEach(TimeRange.allCases) { Text(phrases.text($0.localizationKey)).tag($0) }
            }
            .pickerStyle(.segmented)
            PerformanceChartView(
                sessions: progress.sessionHistory.filter { selectedTimeRange.contains($0.completedAt) },
                dateLabel: phrases.text("chart_date"),
                scoreLabel: phrases.text("chart_score")
            )
            .frame(height: 220)
        }
        .card()
    }

    private func performanceByType(_ progress: UserProgress) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("performance_by_type")
            ForEach(progress.performanceByType.keys.sorted(), id: \.self) { type in
                if let performance = progress.performanceByType[type] {
                    TypePerformanceRow(type: type, performance: performance)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func history(_ progress: UserProgress) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("session_history")
            ForEach(progress.sessionHistory.prefix(10)) { SessionHistoryRow(session: $0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func heading(_ key: String) -> some View {
        Text(localizationManager.localize(key))
            .textStyle(.title3)
            .fontWeight(.semibold)
            .foregroundColor(theme.text)
    }
}

// MARK: - Performance Chart

struct PerformanceChartView: View {
    @Environment(\.theme) private var theme

    let sessions: [SessionHistory]
    let dateLabel: String
    let scoreLabel: String

    var body: some View {
        Chart(sessions) { session in
            LineMark(
                x: .value(dateLabel, session.completedAt),
                y: .value(scoreLabel, session.score)
            )
            .foregroundStyle(theme.accent)
            PointMark(
                x: .value(dateLabel, session.completedAt),
                y: .value(scoreLabel, session.score)
            )
            .foregroundStyle(theme.accent)
        }
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4))
        }
    }
}

// MARK: - Type Performance Row

struct TypePerformanceRow: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    /// Raw value of a `SessionType`, or a name sent by the server.
    let type: String
    let performance: TypePerformance

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(SessionType(rawValue: type).map { localizationManager.localize($0.localizationKey) } ?? type)
                    .textStyle(.headline)
                    .foregroundColor(theme.text)
                Text(localizationManager.phrasebook.counted(performance.sessionsCompleted, "session"))
                    .textStyle(.subheadline)
                    .foregroundColor(theme.secondaryText)
            }
            Spacer()
            if performance.improvement >= 1 {
                Label("\(Int(performance.improvement.rounded()))%", systemImage: "arrow.up")
                    .textStyle(.headline)
                    .foregroundColor(theme.success)
            }
            Text("\(Int(performance.averageScore.rounded()))%")
                .textStyle(.title2)
                .fontWeight(.bold)
                .foregroundColor(theme.text)
        }
        .accessibilityElement(children: .combine)
        .card()
    }
}

// MARK: - Time Range

enum TimeRange: String, CaseIterable, Identifiable {
    case week, month, year, all

    var id: String { rawValue }
    var localizationKey: String { "range_\(rawValue)" }

    func contains(_ date: Date, now: Date = Date()) -> Bool {
        let days: Double
        switch self {
        case .week: days = 7
        case .month: days = 30
        case .year: days = 365
        case .all: return true
        }
        return now.timeIntervalSince(date) <= days * 86_400
    }
}

struct ProgressDashboardView_Previews: PreviewProvider {
    static var previews: some View {
        ProgressDashboardView()
            .environmentObject(AuthenticationManager())
            .environmentObject(APIClient())
            .environmentObject(LocalizationManager())
            .environmentObject(SettingsStore.shared)
    }
}
