//
//  ActionQueue+ContinuedProcessingExecutor.swift
//  Harbour
//

#if os(iOS)
import BackgroundTasks
import CommonOSLog
import Foundation
import OSLog

@available(iOS 26.0, *)
extension ActionQueue {
	actor ContinuedProcessingExecutor: ActionExecuting {
		static let identifierPrefix = "xyz.shameful.Harbour.ActionQueue"
		nonisolated let showsSystemProgress = true

		private struct PendingAction {
			let action: Action
			let context: ExecutionContext
			let operation: Operation
			let continuation: CheckedContinuation<Result<Data?, Error>, Never>
			var task: Task<Void, Never>?
		}

		private var pendingActions: [Action.ID: PendingAction] = [:]
		private let fallbackExecutor = LegacyIOSExecutor()
		private let logger = Logger(.custom(ContinuedProcessingExecutor.self))

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> Data? {
			try Task.checkCancellation()
			let identifier = Self.identifier(for: action)
			let result = await withTaskCancellationHandler {
				await withCheckedContinuation { continuation in
					guard !Task.isCancelled else {
						continuation.resume(returning: Result<Data?, Error>.failure(CancellationError()))
						return
					}
					pendingActions[action.attemptID] = .init(
						action: action,
						context: context,
						operation: operation,
						continuation: continuation,
						task: nil
					)

					let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { [weak self] task in
						guard let continuedTask = task as? BGContinuedProcessingTask else {
							task.setTaskCompleted(success: false)
							return
						}
						let continuedTaskBox = ContinuedTaskBox(continuedTask)
						Task { await self?.start(attemptID: action.attemptID, task: continuedTaskBox) }
					}

					guard registered else {
						runInProcess(attemptID: action.attemptID, reason: ExecutorError.registrationFailed)
						return
					}

					let request = BGContinuedProcessingTaskRequest(
						identifier: identifier,
						title: action.descriptor.title,
						subtitle: action.descriptor.subtitle ?? Progress.Phase.queued.localizedTitle
					)
					request.strategy = .queue

					do {
						try BGTaskScheduler.shared.submit(request)
					} catch {
						// e.g. Background App Refresh is turned off - the app is in the foreground, so run it anyway
						runInProcess(attemptID: action.attemptID, reason: error)
					}
				}
			} onCancel: {
				Task { await self.cancel(actionID: action.id, attemptID: action.attemptID) }
			}
			return try result.get()
		}

		func cancel(actionID: Action.ID, attemptID: UUID) async {
			guard let pendingAction = pendingActions[attemptID] else { return }
			BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.identifier(for: pendingAction.action))
			if let task = pendingAction.task {
				task.cancel()
				await fallbackExecutor.cancel(actionID: actionID, attemptID: attemptID)
			} else {
				finish(attemptID: attemptID, result: .failure(CancellationError()))
			}
		}
	}
}

@available(iOS 26.0, *)
private extension ActionQueue.ContinuedProcessingExecutor {
	enum ExecutorError: LocalizedError {
		case registrationFailed

		var errorDescription: String? {
			String(localized: "ActionQueue.Error.RegistrationFailed")
		}
	}

	static func identifier(for action: ActionQueue.Action) -> String {
		"\(identifierPrefix).\(action.attemptID.uuidString)"
	}

	func start(attemptID: UUID, task continuedTaskBox: ContinuedTaskBox) {
		let continuedTask = continuedTaskBox.task
		guard var pendingAction = pendingActions[attemptID], pendingAction.task == nil else {
			continuedTask.setTaskCompleted(success: false)
			return
		}

		continuedTask.progress.totalUnitCount = 1_000
		continuedTask.expirationHandler = { [weak self] in
			Task { await self?.expire(attemptID: attemptID) }
		}

		let baseContext = pendingAction.context
		let action = pendingAction.action
		let context = ActionQueue.ExecutionContext {
			try await baseContext.start()
		} progressHandler: { progress in
			baseContext.report(progress)
			let fraction = Self.overallFraction(for: progress)
			continuedTaskBox.task.progress.completedUnitCount = Int64(fraction * 1_000)
			continuedTaskBox.task.updateTitle(
				action.descriptor.title,
				subtitle: Self.subtitle(for: progress)
			)
		}

		let operation = pendingAction.operation
		let actionTask = Task {
			do {
				try await context.start()
				let result = try await operation(context)
				await context.finishReporting()
				try Task.checkCancellation()
				continuedTaskBox.task.progress.completedUnitCount = continuedTaskBox.task.progress.totalUnitCount
				continuedTaskBox.task.setTaskCompleted(success: true)
				finish(attemptID: attemptID, result: .success(result))
			} catch {
				await context.finishReporting()
				continuedTaskBox.task.setTaskCompleted(success: false)
				finish(attemptID: attemptID, result: .failure(error))
			}
		}
		pendingAction.task = actionTask
		pendingActions[attemptID] = pendingAction
	}

	func expire(attemptID: UUID) {
		pendingActions[attemptID]?.task?.cancel()
	}

	/// Runs the action without continued processing, the same way as on older systems.
	func runInProcess(attemptID: UUID, reason: Error) {
		guard var pendingAction = pendingActions[attemptID] else { return }
		logger.warning("Unable to schedule continued processing, running in-process: \(reason.localizedDescription, privacy: .public)")
		let fallbackExecutor = fallbackExecutor
		let action = pendingAction.action
		let context = pendingAction.context
		let operation = pendingAction.operation
		pendingAction.task = Task {
			do {
				let result = try await fallbackExecutor.execute(action, context: context, operation: operation)
				finish(attemptID: attemptID, result: .success(result))
			} catch {
				finish(attemptID: attemptID, result: .failure(error))
			}
		}
		pendingActions[attemptID] = pendingAction
	}

	func finish(attemptID: UUID, result: Result<Data?, Error>) {
		guard let pendingAction = pendingActions.removeValue(forKey: attemptID) else { return }
		pendingAction.continuation.resume(returning: result)
	}

	nonisolated static func overallFraction(for progress: ActionQueue.Progress) -> Double {
		switch progress.phase {
		case .queued: 0
		case .preparing: 0.05
		case .sendingRequest: 0.1 + (progress.request?.fractionCompleted ?? 0) * 0.35
		case .waitingForResponse: 0.5
		case .receivingResponse: 0.5 + (progress.response?.fractionCompleted ?? 0) * 0.4
		case .decodingResponse: 0.92
		case .applyingResult: 0.97
		case .complete: 1
		}
	}

	nonisolated static func subtitle(for progress: ActionQueue.Progress) -> String {
		if let fraction = progress.fractionCompleted {
			return fraction.formatted(.percent.precision(.fractionLength(0)))
		}
		return progress.phase.localizedTitle
	}
}

@available(iOS 26.0, *)
private final class ContinuedTaskBox: @unchecked Sendable {
	let task: BGContinuedProcessingTask

	init(_ task: BGContinuedProcessingTask) {
		self.task = task
	}
}
#endif
