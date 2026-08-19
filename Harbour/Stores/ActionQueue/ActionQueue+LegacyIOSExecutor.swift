//
//  ActionQueue+LegacyIOSExecutor.swift
//  Harbour
//

#if os(iOS)
import Foundation
import UIKit

extension ActionQueue {
	actor LegacyIOSExecutor: ActionExecuting {
		nonisolated let showsSystemProgress = false
		private var tasks: [UUID: Task<Data?, Error>] = [:]
		private var backgroundTaskIDs: [UUID: UIBackgroundTaskIdentifier] = [:]

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> Data? {
			try Task.checkCancellation()
			let attemptID = action.attemptID
			let backgroundTaskID = await MainActor.run {
				UIApplication.shared.beginBackgroundTask(withName: action.descriptor.title) { [weak self] in
					Task { await self?.expire(attemptID: attemptID) }
				}
			}
			backgroundTaskIDs[attemptID] = backgroundTaskID

			do {
				try await context.start()
				try Task.checkCancellation()
				let task = Task {
					try Task.checkCancellation()
					return try await operation(context)
				}
				tasks[attemptID] = task
				let result = try await task.value
				await endBackgroundTask(attemptID: attemptID)
				tasks[attemptID] = nil
				return result
			} catch {
				await endBackgroundTask(attemptID: attemptID)
				tasks[attemptID] = nil
				throw error
			}
		}

		func cancel(actionID: Action.ID, attemptID: UUID) async {
			tasks[attemptID]?.cancel()
			await endBackgroundTask(attemptID: attemptID)
		}

		private func expire(attemptID: UUID) async {
			tasks[attemptID]?.cancel()
			await endBackgroundTask(attemptID: attemptID)
		}

		private func endBackgroundTask(attemptID: UUID) async {
			guard let backgroundTaskID = backgroundTaskIDs.removeValue(forKey: attemptID), backgroundTaskID != .invalid else { return }
			await MainActor.run {
				UIApplication.shared.endBackgroundTask(backgroundTaskID)
			}
		}
	}
}
#endif
