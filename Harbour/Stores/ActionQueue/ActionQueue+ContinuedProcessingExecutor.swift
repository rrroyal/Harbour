//
//  ActionQueue+ContinuedProcessingExecutor.swift
//  Harbour
//

#if os(iOS)
import BackgroundTasks
import Foundation

@available(iOS 26.0, *)
extension ActionQueue {
	actor ContinuedProcessingExecutor: ActionExecuting {
		static let identifierPrefix = "xyz.shameful.Harbour.ActionQueue"

		private struct PendingAction {
			let action: Action
			let context: ExecutionContext
			let operation: Operation
			let continuation: CheckedContinuation<Result<Data?, Error>, Never>
			var task: Task<Void, Never>?
		}

		private var pendingActions: [Action.ID: PendingAction] = [:]

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> Data? {
			let identifier = Self.identifier(for: action)
			let result = await withCheckedContinuation { continuation in
				pendingActions[action.id] = .init(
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
					Task { await self?.start(actionID: action.id, task: continuedTaskBox) }
				}

				guard registered else {
					Task { await self.failSubmission(actionID: action.id, error: ExecutorError.registrationFailed) }
					return
				}

				let request = BGContinuedProcessingTaskRequest(
					identifier: identifier,
					title: action.descriptor.title,
					subtitle: action.descriptor.subtitle ?? String(localized: "ActionQueue.Phase.Queued")
				)
				request.strategy = .queue

				do {
					try BGTaskScheduler.shared.submit(request)
				} catch {
					Task { await self.failSubmission(actionID: action.id, error: error) }
				}
			}
			return try result.get()
		}

		func cancel(actionID: Action.ID) {
			guard let pendingAction = pendingActions[actionID] else { return }
			BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.identifier(for: pendingAction.action))
			pendingAction.task?.cancel()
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

	func start(actionID: ActionQueue.Action.ID, task continuedTaskBox: ContinuedTaskBox) {
		let continuedTask = continuedTaskBox.task
		guard var pendingAction = pendingActions[actionID], pendingAction.task == nil else {
			continuedTask.setTaskCompleted(success: false)
			return
		}

		continuedTask.progress.totalUnitCount = 1_000
		continuedTask.expirationHandler = { [weak self] in
			Task { await self?.expire(actionID: actionID) }
		}

		let baseContext = pendingAction.context
		let action = pendingAction.action
		let context = ActionQueue.ExecutionContext { progress in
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
				let result = try await operation(context)
				try Task.checkCancellation()
				continuedTaskBox.task.progress.completedUnitCount = continuedTaskBox.task.progress.totalUnitCount
				continuedTaskBox.task.setTaskCompleted(success: true)
				await finish(actionID: actionID, result: .success(result))
			} catch {
				continuedTaskBox.task.setTaskCompleted(success: false)
				await finish(actionID: actionID, result: .failure(error))
			}
		}
		pendingAction.task = actionTask
		pendingActions[actionID] = pendingAction
	}

	func expire(actionID: ActionQueue.Action.ID) {
		pendingActions[actionID]?.task?.cancel()
	}

	func failSubmission(actionID: ActionQueue.Action.ID, error: Error) {
		guard let pendingAction = pendingActions.removeValue(forKey: actionID) else { return }
		pendingAction.continuation.resume(returning: .failure(error))
	}

	func finish(actionID: ActionQueue.Action.ID, result: Result<Data?, Error>) {
		guard let pendingAction = pendingActions.removeValue(forKey: actionID) else { return }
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
		return String(localized: "ActionQueue.Phase.\(progress.phase.rawValue)")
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
