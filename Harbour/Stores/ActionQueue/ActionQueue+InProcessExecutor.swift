//
//  ActionQueue+InProcessExecutor.swift
//  Harbour
//

import Foundation

	extension ActionQueue {
	actor InProcessExecutor: ActionExecuting {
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
