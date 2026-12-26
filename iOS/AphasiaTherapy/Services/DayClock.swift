//
//  DayClock.swift
//  AphasiaTherapy
//
//  Knows which day it is, also when the app stays open overnight. The daily practice
//  must not still be "done" the next morning.
//

import Combine
import UIKit

final class DayClock: ObservableObject {
    /// The start of the current day.
    @Published private(set) var today: Date

    private var updates: AnyCancellable?

    init(notifications: NotificationCenter = .default, now: @escaping () -> Date = { Date() }) {
        func day() -> Date { Calendar.current.startOfDay(for: now()) }
        today = day()
        // An app in the background may hear nothing at midnight, so it also looks when
        // it is opened again.
        updates = notifications.publisher(for: UIApplication.didBecomeActiveNotification)
            .merge(with: notifications.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main))
            .sink { [weak self] _ in
                let current = day()
                if let self, self.today != current { self.today = current }
            }
    }
}
