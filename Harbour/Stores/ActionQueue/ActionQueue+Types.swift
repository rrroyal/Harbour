//
//  ActionQueue+Types.swift
//  Harbour
//

import Foundation
import Synchronization

extension ActionQueue {
	struct Descriptor: Codable, Equatable, Sendable {
		enum TerminalAction: String, Codable, Equatable, Sendable {
			case none
			case openStack
			case retryOperation
		}

		var kind: String
		var title: String
		var subtitle: String?
		var targetServerURL: URL?
		var recoveryData: Data?
		var successAction: TerminalAction = .none
		var failureAction: TerminalAction = .none

		private enum CodingKeys: String, CodingKey {
			case kind
			case title
			case subtitle
			case targetServerURL
			case recoveryData
			case successAction
			case failureAction
		}

		init(
			kind: String,
			title: String,
			subtitle: String?,
			targetServerURL: URL?,
			recoveryData: Data?,
			successAction: TerminalAction = .none,
			failureAction: TerminalAction = .none
		) {
			self.kind = kind
			self.title = title
			self.subtitle = subtitle
			self.targetServerURL = targetServerURL
			self.recoveryData = recoveryData
			self.successAction = successAction
			self.failureAction = failureAction
		}

		init(from decoder: Decoder) throws {
			let container = try decoder.container(keyedBy: CodingKeys.self)
			self.kind = try container.decode(String.self, forKey: .kind)
			self.title = try container.decode(String.self, forKey: .title)
			self.subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle)
			self.targetServerURL = try container.decodeIfPresent(URL.self, forKey: .targetServerURL)
			self.recoveryData = try container.decodeIfPresent(Data.self, forKey: .recoveryData)
			self.successAction = try container.decodeIfPresent(TerminalAction.self, forKey: .successAction) ?? .none
			self.failureAction = try container.decodeIfPresent(TerminalAction.self, forKey: .failureAction) ?? .none
		}
	}

	static let debugRequestKind = "debug.mock-request"

	struct Action: Identifiable, Sendable {
		let id: UUID
		let attemptID: UUID
		let descriptor: Descriptor

		init(id: UUID = UUID(), attemptID: UUID = UUID(), descriptor: Descriptor) {
			self.id = id
			self.attemptID = attemptID
			self.descriptor = descriptor
		}
	}

	struct ExecutionContext: Sendable {
		private let startHandler: @Sendable () async throws -> Void
		private let progressReporter: ProgressReporter

		init(
			startHandler: @escaping @Sendable () async throws -> Void,
			progressHandler: @escaping @Sendable (Progress) async -> Void
		) {
			self.startHandler = startHandler
			self.progressReporter = ProgressReporter(handler: progressHandler)
		}

		func start() async throws {
			try await startHandler()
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
		) async throws -> Data?

		func cancel(actionID: Action.ID, attemptID: UUID) async
	}

	struct Progress: Codable, Equatable, Sendable {
		enum Phase: String, Codable, CaseIterable, Sendable {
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

	struct Transfer: Codable, Equatable, Sendable {
		var completedByteCount: Int64
		var expectedByteCount: Int64?
		var fractionCompleted: Double?
	}

	struct Failure: Codable, Equatable, Sendable {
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

	enum State: Codable, Equatable, Sendable {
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

	struct Snapshot: Identifiable, Codable, Equatable, Sendable {
		let id: UUID
		let attemptID: UUID
		let attempt: Int
		let descriptor: Descriptor
		let state: State
		let progress: Progress
		let result: Data?
		let submittedAt: Date
		let startedAt: Date?
		let completedAt: Date?
		let isVisible: Bool

		init(_ record: Record) {
			self.id = record.id
			self.attemptID = record.attemptID
			self.attempt = record.attempt
			self.descriptor = record.descriptor
			self.state = record.state
			self.progress = record.progress
			self.result = record.result
			self.submittedAt = record.submittedAt
			self.startedAt = record.startedAt
			self.completedAt = record.completedAt
			self.isVisible = record.isVisible
		}
	}

	struct Record: Identifiable, Codable, Sendable {
		let id: UUID
		let attemptID: UUID
		var attempt: Int
		var descriptor: Descriptor
		var state: State
		var progress: Progress
		var result: Data?
		var submittedAt: Date
		var startedAt: Date?
		var completedAt: Date?
		var isVisible: Bool

		init(action: Action, attempt: Int = 1) {
			self.id = action.id
			self.attemptID = action.attemptID
			self.attempt = attempt
			self.descriptor = action.descriptor
			self.state = .queued
			self.progress = .init()
			self.result = nil
			self.submittedAt = .now
			self.startedAt = nil
			self.completedAt = nil
			self.isVisible = true
		}

		init(
			id: UUID,
			attemptID: UUID,
			attempt: Int,
			descriptor: Descriptor,
			state: State,
			progress: Progress,
			result: Data?,
			submittedAt: Date,
			startedAt: Date?,
			completedAt: Date?,
			isVisible: Bool
		) {
			self.id = id
			self.attemptID = attemptID
			self.attempt = attempt
			self.descriptor = descriptor
			self.state = state
			self.progress = progress
			self.result = result
			self.submittedAt = submittedAt
			self.startedAt = startedAt
			self.completedAt = completedAt
			self.isVisible = isVisible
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
