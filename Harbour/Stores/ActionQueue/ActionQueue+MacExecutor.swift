//
//  ActionQueue+MacExecutor.swift
//  Harbour
//

#if os(macOS)
import Foundation

extension ActionQueue {
	actor MacExecutor: ActionExecuting {
		private var tasks: [Action.ID: Task<Data?, Error>] = [:]

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> Data? {
			let processInfo = ProcessInfo.processInfo
			let activity = processInfo.beginActivity(
				options: .userInitiatedAllowingIdleSystemSleep,
				reason: action.descriptor.title
			)
			defer { processInfo.endActivity(activity) }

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
#endif
