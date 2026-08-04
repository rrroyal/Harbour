//
//  ActionQueue+InProcessExecutor.swift
//  Harbour
//

import Foundation

extension ActionQueue {
	actor InProcessExecutor: ActionExecuting {
		private var tasks: [Action.ID: Task<Data?, Error>] = [:]

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> Data? {
			let task = Task { try await operation(context) }
			tasks[action.id] = task
			defer { tasks[action.id] = nil }
			return try await task.value
		}

		func cancel(actionID: Action.ID) {
			tasks[actionID]?.cancel()
		}
	}
}
