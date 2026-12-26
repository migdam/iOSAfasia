//
//  SessionCompletionView.swift
//  AphasiaTherapy
//
//  The result of a session
//

import SwiftUI

struct SessionCompletionView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let engine: SessionEngine
    let onClose: () -> Void

    @State private var shownAt = Date()

    private var phrases: Phrasebook { localizationManager.phrasebook }
    private var total: Int { engine.session.exercises.count }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if total == 0 {
                    Text(phrases.text("no_exercises"))
                        .textStyle(.title2)
                        .foregroundColor(theme.text)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 80))
                        .foregroundColor(theme.success)
                        .accessibilityHidden(true)
                    Text(phrases.text("session_complete"))
                        .textStyle(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(theme.text)
                        .accessibilityIdentifier("session-complete")
                    results
                }
            }
            .multilineTextAlignment(.center)
            .padding(16)
            .padding(.top, 32)
            .readableWidth()
        }
        .safeAreaInset(edge: .bottom) {
            Button(phrases.text("back")) {
                // Not with the second half of a double tap on "Finish", in the same place.
                if Date().timeIntervalSince(shownAt) > 0.7 { onClose() }
            }
                .buttonStyle(.primary)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("done")
                .padding(16)
                .readableWidth()
                .background(theme.background.ignoresSafeArea(edges: .bottom))
        }
    }

    private var results: some View {
        VStack(spacing: 16) {
            row("correct_answers", "\(engine.creditedCount) / \(total)", "checkmark.circle.fill", theme.success)
            row("on_your_own", "\(engine.independentCount) / \(total)", "star.fill", theme.accent)
            if engine.cuesUsed > 0 {
                row("hints_used", "\(engine.cuesUsed)", "lightbulb.fill", theme.warning)
            }
            row("time_taken", String(format: "%d:%02d", engine.activeSeconds / 60, engine.activeSeconds % 60),
                "clock.fill", theme.secondaryText)
        }
        .card()
    }

    private func row(_ key: String, _ value: String, _ icon: String, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .textStyle(.title3)
                .foregroundColor(color)
                .frame(width: 32)
                .accessibilityHidden(true)
            Text(localizationManager.localize(key))
                .textStyle(.title3)
                .foregroundColor(theme.text)
                .multilineTextAlignment(.leading)
            Spacer()
            Text(value)
                .textStyle(.title2)
                .fontWeight(.bold)
                .foregroundColor(theme.text)
        }
        .accessibilityElement(children: .combine)
    }
}
