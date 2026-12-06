//
//  ActionQueue+BackgroundTimeExecutor.swift
//  Harbour
//

#if os(iOS)
import Foundation
import UIKit

extension ActionQueue {
	actor BackgroundTimeExecutor: ActionExecuting {
		nonisolated let showsSystemProgress = false
		private var tasks: [UUID: Task<QueuedActionOutput?, Error>] = [:]
		private var backgroundTasks: [UUID: BackgroundTask] = [:]

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> QueuedActionOutput? {
			try Task.checkCancellation()
			let attemptID = action.attemptID
			let backgroundTask = await MainActor.run {
				BackgroundTask(name: action.descriptor.title) { [weak self] in
					Task { await self?.expire(attemptID: attemptID) }
				}
			}
			backgroundTasks[attemptID] = backgroundTask

			do {
				try await context.start()
				try Task.checkCancellation()
				// Unstructured, so that it can be cancelled when the background task expires
				let task = Task { try await operation(context) }
				tasks[attemptID] = task
				let result = try await withTaskCancellationHandler {
					try await task.value
				} onCancel: {
					task.cancel()
				}
				await endBackgroundTask(attemptID: attemptID)
				tasks[attemptID] = nil
				return result
			} catch {
				await endBackgroundTask(attemptID: attemptID)
				tasks[attemptID] = nil
				throw error
			}
		}

		private func expire(attemptID: UUID) async {
			tasks[attemptID]?.cancel()
			await endBackgroundTask(attemptID: attemptID)
		}

		private func endBackgroundTask(attemptID: UUID) async {
			guard let backgroundTask = backgroundTasks.removeValue(forKey: attemptID) else { return }
			await backgroundTask.end()
		}
	}
}

// MARK: - BackgroundTask

@MainActor
private final class BackgroundTask {
	private var identifier = UIBackgroundTaskIdentifier.invalid

	init(name: String, expirationHandler: @escaping @Sendable () -> Void) {
		identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
			// UIKit requires ending the task before the expiration handler returns
			self?.end()
			expirationHandler()
		}
	}

	func end() {
		guard identifier != .invalid else { return }
		UIApplication.shared.endBackgroundTask(identifier)
		identifier = .invalid
	}
}
#endif
