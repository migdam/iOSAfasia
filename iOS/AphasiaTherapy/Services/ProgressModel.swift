//
//  ProgressModel.swift
//  AphasiaTherapy
//
//  Loads results for the screens that show them. Without a connection the results
//  kept on the device are shown, so there is always something to see.
//

import Foundation

@MainActor
final class ProgressModel: ObservableObject {
    enum Status { case upToDate, offline, loginNeeded }

    @Published private(set) var progress: UserProgress?
    @Published private(set) var status = Status.upToDate
    /// Results that have not reached the server yet.
    @Published private(set) var waitingCount = 0

    func load(using authManager: AuthenticationManager, _ apiClient: APIClient) async {
        let local = LocalProgressStore.shared.userProgress()
        guard let token = authManager.authToken, let userId = authManager.currentUser?.id else {
            progress = local
            status = .upToDate
            waitingCount = 0
            return
        }

        // Shown at once; the answer of the server may take a while.
        if progress == nil { progress = local }
        await apiClient.sendPendingProgress(userId: userId, token: token)
        waitingCount = PendingProgressQueue.shared.entries(userId: userId).count
        do {
            progress = try await apiClient.getUserProgress(token: token).combined(with: local)
            status = .upToDate
        } catch APIError.unauthorized {
            progress = local
            status = .loginNeeded
        } catch {
            progress = local
            status = .offline
        }
    }
}

extension APIClient {
    /// Sends results that could not be sent earlier.
    func sendPendingProgress(userId: String, token: String) async {
        await PendingProgressQueue.shared.sendAll(userId: userId) { submission in
            _ = try await self.submitSessionProgress(token: token, sessionId: submission.sessionId, progress: submission)
        }
    }
}
