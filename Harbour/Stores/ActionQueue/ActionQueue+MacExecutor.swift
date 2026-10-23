//
//  ActionQueue+MacExecutor.swift
//  Harbour
//

#if os(macOS) || targetEnvironment(macCatalyst)
import Foundation

extension ActionQueue {
	actor MacExecutor: ActionExecuting {
		nonisolated let showsSystemProgress = false

		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> QueuedActionOutput? {
			try Task.checkCancellation()
			try await context.start()
			try Task.checkCancellation()
			let processInfo = ProcessInfo.processInfo
			let activity = processInfo.beginActivity(
				options: .userInitiatedAllowingIdleSystemSleep,
				reason: action.descriptor.title
			)
			defer { processInfo.endActivity(activity) }
			return try await operation(context)
		}
	}
}
#endif
