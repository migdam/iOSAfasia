//
//  ReminderService.swift
//  AphasiaTherapy
//
//  A daily reminder to practice. Memory and planning are often affected after a
//  stroke, so it should not depend on remembering.
//

import Foundation
import UserNotifications

enum ReminderService {
    private static let identifier = "daily-practice"

    /// Schedules the reminder. Returns false when notifications are not allowed.
    static func schedule(hour: Int, minute: Int, phrasebook: Phrasebook) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let isAllowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard isAllowed else {
            cancel()
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = phrasebook.text("reminder_title")
        content.body = phrasebook.text("reminder_body")
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: hour, minute: minute),
            repeats: true
        )
        // The same identifier replaces a reminder set earlier.
        do {
            try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
