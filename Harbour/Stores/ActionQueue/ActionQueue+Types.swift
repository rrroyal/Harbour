//
//  ActionQueue+Types.swift
//  Harbour
//

import Foundation
import Synchronization

extension ActionQueue {
	struct Descriptor: Equatable, Sendable {
		enum Kind: Equatable, Sendable {
			case createStack
			case updateStack
			case containerOperation(QueuedAction.ContainerOperation.Operation)
			case stackOperation(QueuedAction.StackOperation.Operation)
		}

		enum Route: Equatable, Sendable {
			case none
			case editor
			case stackDetails
		}

		var kind: Kind
		var title: String
		var subtitle: String?
		var targetServerURL: URL?
		/// Action to reopen in an editor when it fails.
		var action: QueuedAction?
		var successRoute: Route = .none
		var failureRoute: Route = .none
		/// Whether the action may take minutes - executors can keep it running in the background longer.
		var isLongRunning = false
	}

	struct Action: Identifiable, Sendable {
		var id = UUID()
		var attemptID = UUID()
		let descriptor: Descriptor
	}

	struct ExecutionContext: Sendable {
		private let startHandler: @Sendable () async throws -> Void
		private let systemProgressHandler: @Sendable () async -> Void
		private let progressReporter: ProgressReporter

		init(
			startHandler: @escaping @Sendable () async throws -> Void,
			systemProgressHandler: @escaping @Sendable () async -> Void = { },
			progressHandler: @escaping @Sendable (Progress) async -> Void
		) {
			self.startHandler = startHandler
			self.systemProgressHandler = systemProgressHandler
			self.progressReporter = ProgressReporter(handler: progressHandler)
		}

		func start() async throws {
			try await startHandler()
		}

		/// Records that the system presents progress of the action (e.g. in a Live Activity).
		func reportSystemProgress() async {
			await systemProgressHandler()
		}

		func report(_ progress: Progress) {
			progressReporter.report(progress)
		}

		func finishReporting() async {
			await progressReporter.finish()
		}
	}

	protocol ActionExecuting: Sendable {
		func execute(
			_ action: Action,
			context: ExecutionContext,
			operation: @escaping Operation
		) async throws -> QueuedActionOutput?
	}

	struct Progress: Equatable, Sendable {
		enum Phase: Sendable {
			case queued
			case preparing
			case sendingRequest
			case waitingForResponse
			case receivingResponse
			case decodingResponse
			case applyingResult
			case complete
		}

		var phase: Phase = .queued
		var fractionCompleted: Double?
		var request: Transfer?
		var response: Transfer?
	}

	struct Transfer: Equatable, Sendable {
		var completedByteCount: Int64
		var expectedByteCount: Int64?
		var fractionCompleted: Double?
	}

	struct Failure: Equatable, Sendable {
		var description: String
		var failureReason: String?

		init(description: String, failureReason: String?) {
			self.description = description
			self.failureReason = failureReason
		}

		init(_ error: Error) {
			self.description = error.localizedDescription
			self.failureReason = (error as? LocalizedError)?.failureReason
		}
	}

	enum State: Equatable, Sendable {
		case queued
		case running
		case success
		case failure(Failure)
		case interrupted(Failure)

		var isActive: Bool {
			switch self {
			case .queued, .running: true
			case .success, .failure, .interrupted: false
			}
		}
	}

	typealias Snapshot = Record

	struct Record: Identifiable, Equatable, Sendable {
		let id: UUID
		let attemptID: UUID
		var attempt: Int
		var descriptor: Descriptor
		var state: State
		var progress: Progress
		var output: QueuedActionOutput?
		var submittedAt: Date
		var startedAt: Date?
		var completedAt: Date?
		/// Whether the system presents progress of the action (e.g. in a Live Activity).
		var showsSystemProgress = false

		init(action: Action, attempt: Int = 1) {
			self.id = action.id
			self.attemptID = action.attemptID
			self.attempt = attempt
			self.descriptor = action.descriptor
			self.state = .queued
			self.progress = .init()
			self.output = nil
			self.submittedAt = .now
			self.startedAt = nil
			self.completedAt = nil
		}
	}
}

private final class ProgressReporter: Sendable {
	private struct State: Sendable {
		var tail: Task<Void, Never>?
		var acceptsReports = true
	}

	private let state = Mutex(State())
	private let handler: @Sendable (ActionQueue.Progress) async -> Void

	init(handler: @escaping @Sendable (ActionQueue.Progress) async -> Void) {
		self.handler = handler
	}

	func report(_ progress: ActionQueue.Progress) {
		state.withLock { state in
			guard state.acceptsReports else { return }
			let previous = state.tail
			let handler = handler
			state.tail = Task {
				await previous?.value
				await handler(progress)
			}
		}
	}

	func finish() async {
		let tail = state.withLock { state in
			state.acceptsReports = false
			return state.tail
		}
		await tail?.value
	}
}
