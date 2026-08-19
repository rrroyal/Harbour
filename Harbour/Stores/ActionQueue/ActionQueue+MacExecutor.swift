//
//  ActionQueue+MacExecutor.swift
//  Harbour
//

#if os(macOS)
import Foundation

	extension ActionQueue {
	actor MacExecutor: ActionExecuting {
		nonisolated let showsSystemProgress = false
		private var tasks: [UUID: Task<Data?, Error>] = [:]

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> Data? {
			try Task.checkCancellation()
			try await context.start()
			try Task.checkCancellation()
			let processInfo = ProcessInfo.processInfo
			let activity = processInfo.beginActivity(
				options: .userInitiatedAllowingIdleSystemSleep,
				reason: action.descriptor.title
			)
			defer { processInfo.endActivity(activity) }

			let task = Task {
				try Task.checkCancellation()
				return try await operation(context)
			}
			tasks[action.attemptID] = task
			defer { tasks[action.attemptID] = nil }
			return try await task.value
		}

		func cancel(actionID: Action.ID, attemptID: UUID) {
			tasks[attemptID]?.cancel()
		}
	}
}
#endif
