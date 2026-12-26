//
//  SessionPersistence.swift
//  AphasiaTherapy
//
//  Makes sure work is not lost: an unfinished session can be resumed, and results
//  that could not be sent are kept and sent later.
//
//  Fatigue is common after a stroke. Stopping halfway should cost nothing.
//

import Foundation

// MARK: - Unfinished session

struct SessionDraft: Codable, Equatable {
    let engine: SessionEngine
    let savedAt: Date
}

/// Keeps the latest unfinished session.
final class SessionDraftStore {
    static let shared = SessionDraftStore()

    /// After a week, starting afresh makes more sense than continuing.
    static let maxAge: TimeInterval = 7 * 24 * 60 * 60

    private let key = "session_draft"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Saves a session that has been started and not finished; removes it otherwise.
    func save(_ engine: SessionEngine, now: Date = Date()) {
        guard engine.phase != .finished else { clear(); return }
        guard !engine.responses.isEmpty else { return }
        defaults.setCodable(SessionDraft(engine: engine, savedAt: now), forKey: key)
    }

    func load(now: Date = Date()) -> SessionDraft? {
        guard let draft: SessionDraft = defaults.codable(forKey: key) else { return nil }
        guard now.timeIntervalSince(draft.savedAt) < Self.maxAge else { clear(); return nil }
        return draft
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}

// MARK: - Results waiting to be sent

struct PendingSubmission: Codable, Equatable, Identifiable {
    let id: String
    /// Whose result it is. Another person may log in on a shared device.
    let userId: String
    let submission: ProgressSubmission
    let completedAt: Date
}

/// What to do with a result after trying to send it.
enum SubmissionVerdict: Equatable {
    case sent
    /// The server will never accept it, so trying again is pointless.
    case rejected
    /// No connection, or a problem that may pass.
    case retryLater

    init(error: Error) {
        guard let error = error as? APIError else { self = .retryLater; return }
        switch error {
        case .decodingError:
            // The server answered with success; only its reply was not understood.
            // Sending again would store the result twice.
            self = .sent
        case .httpError(let status) where (400..<500).contains(status) && ![408, 425, 429].contains(status):
            self = .rejected
        default:
            self = .retryLater
        }
    }
}

final class PendingProgressQueue {
    static let shared = PendingProgressQueue()

    static let maxEntries = 100

    private let key = "pending_progress"
    private let defaults: UserDefaults
    private let lock = NSLock()
    private var isSending = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func add(_ submission: ProgressSubmission, userId: String, now: Date = Date()) {
        update { entries in
            entries.append(PendingSubmission(id: UUID().uuidString, userId: userId, submission: submission, completedAt: now))
            entries = Array(entries.suffix(Self.maxEntries))
        }
    }

    func entries(userId: String) -> [PendingSubmission] {
        load().filter { $0.userId == userId }
    }

    /// Tries to send everything that is waiting for this person, oldest first. Stops
    /// at the first problem that may pass, since the next one would fail as well.
    /// Returns how many results were sent.
    ///
    /// Several screens may ask for this at the same time. Only one of them sends, or
    /// the server would receive the same result twice.
    @discardableResult
    func sendAll(userId: String, using send: (ProgressSubmission) async throws -> Void) async -> Int {
        guard beginSending() else { return 0 }
        defer { endSending() }

        var sent = 0
        while let entry = entries(userId: userId).first {
            let verdict: SubmissionVerdict
            do {
                try await send(entry.submission)
                verdict = .sent
            } catch {
                verdict = SubmissionVerdict(error: error)
            }
            if verdict == .retryLater { break }
            update { entries in entries.removeAll { $0.id == entry.id } }
            if verdict == .sent { sent += 1 }
        }
        return sent
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }

    private func beginSending() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !isSending else { return false }
        isSending = true
        return true
    }

    private func endSending() {
        lock.lock()
        defer { lock.unlock() }
        isSending = false
    }

    private func load() -> [PendingSubmission] {
        defaults.codable(forKey: key) ?? []
    }

    /// Reads, changes and saves as one step. Results may be added while others are
    /// being sent.
    private func update(_ change: (inout [PendingSubmission]) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        var entries = load()
        change(&entries)
        defaults.setCodable(entries, forKey: key)
    }
}
