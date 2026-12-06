//
//  ActionQueue.swift
//  Harbour
//

import Foundation

/// Executes and records user-initiated asynchronous actions for the lifetime of the process.
actor ActionQueue {
	typealias Operation = @Sendable (ExecutionContext) async throws -> QueuedActionOutput?
	private static let historyLimit = 10

	private let executor: any ActionExecuting
	private var tasks: [Action.ID: (attemptID: UUID, task: Task<Void, Never>)] = [:]
	private var continuations: [UUID: AsyncStream<[Snapshot]>.Continuation] = [:]
	private var records: [Record] = []

	init(executor: any ActionExecuting) {
		self.executor = executor
	}

	/// Adds and starts an action.
	@discardableResult
	func submit(
		descriptor: Descriptor,
		operation: @escaping Operation
	) -> Action.ID {
		let action = Action(descriptor: descriptor)
		records.append(Record(action: action))
		trimHistory()
		publish()
		start(action, operation: operation)
		return action.id
	}

	/// Returns the latest immutable queue snapshots.
	func currentSnapshots() -> [Snapshot] {
		records
	}

	/// Produces queue snapshots whenever an action changes.
	func snapshots() -> AsyncStream<[Snapshot]> {
		let id = UUID()
		let (stream, continuation) = AsyncStream.makeStream(
			of: [Snapshot].self,
			bufferingPolicy: .bufferingNewest(1)
		)
		continuations[id] = continuation
		continuation.yield(records)
		continuation.onTermination = { [weak self] _ in
			Task { await self?.removeContinuation(id: id) }
		}
		return stream
	}

	/// Cancels an active action.
	func cancel(actionID: Action.ID) {
		guard let record = records.first(where: { $0.id == actionID && $0.state.isActive }) else { return }
		updateTerminal(actionID: actionID, attemptID: record.attemptID) {
			$0.state = .interrupted(.init(
				description: String(localized: "ActionQueue.Error.Cancelled"),
				failureReason: nil
			))
			$0.completedAt = .now
		}
		if tasks[actionID]?.attemptID == record.attemptID {
			tasks[actionID]?.task.cancel()
		}
	}

	/// Replaces a terminal action with a new attempt using updated metadata and work.
	@discardableResult
	func retry(
		actionID: Action.ID,
		descriptor: Descriptor,
		operation: @escaping Operation
	) -> Action.ID? {
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return nil }
		let action = Action(id: actionID, attemptID: UUID(), descriptor: descriptor)
		records[index] = Record(action: action, attempt: records[index].attempt + 1)
		publish()
		start(action, operation: operation)
		return actionID
	}
}

private extension ActionQueue {
	func start(_ action: Action, operation: @escaping Operation) {
		let task = Task { [weak self] in
			guard let self else { return }
			await self.execute(action, operation: operation)
		}
		tasks[action.id] = (action.attemptID, task)
	}

	func execute(_ action: Action, operation: @escaping Operation) async {
		defer { cleanup(action) }

		let context = ExecutionContext {
			try await self.markRunning(action)
		} systemProgressHandler: { [weak self] in
			await self?.markShowsSystemProgress(actionID: action.id, attemptID: action.attemptID)
		} progressHandler: { [weak self] progress in
			await self?.report(progress, for: action.id, attemptID: action.attemptID)
		}

		do {
			let result = try await executor.execute(action, context: context, operation: operation)
			await context.finishReporting()
			try Task.checkCancellation()
			updateTerminal(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .success
				$0.progress.phase = .complete
				$0.progress.fractionCompleted = 1
				$0.output = result
				$0.descriptor.action = nil
				$0.completedAt = .now
			}
		} catch where error is CancellationError || (error as? URLError)?.code == .cancelled {
			await context.finishReporting()
			updateTerminal(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .interrupted(.init(
					description: String(localized: "ActionQueue.Error.Cancelled"),
					failureReason: nil
				))
				$0.completedAt = .now
			}
		} catch {
			await context.finishReporting()
			updateTerminal(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .failure(.init(error))
				$0.completedAt = .now
			}
		}
	}

	func markRunning(_ action: Action) throws {
		try Task.checkCancellation()
		guard let index = records.firstIndex(where: {
			$0.id == action.id && $0.attemptID == action.attemptID && $0.state == .queued
		}) else { throw CancellationError() }
		records[index].state = .running
		records[index].startedAt = .now
		records[index].progress.phase = .preparing
		publish()
	}

	func markShowsSystemProgress(actionID: Action.ID, attemptID: UUID) {
		guard let index = records.firstIndex(where: {
			$0.id == actionID && $0.attemptID == attemptID && $0.state.isActive
		}) else { return }
		records[index].showsSystemProgress = true
		publish()
	}

	func report(_ progress: Progress, for actionID: Action.ID, attemptID: UUID) {
		guard let index = records.firstIndex(where: {
			$0.id == actionID && $0.attemptID == attemptID && $0.state.isActive
		}) else { return }
		records[index].progress = progress
		publish()
	}

	func updateTerminal(
		actionID: Action.ID,
		attemptID: UUID,
		mutation: (inout Record) -> Void
	) {
		guard let index = records.firstIndex(where: { $0.id == actionID && $0.attemptID == attemptID }) else { return }
		mutation(&records[index])
		trimHistory()
		publish()
	}

	func cleanup(_ action: Action) {
		if tasks[action.id]?.attemptID == action.attemptID {
			tasks[action.id] = nil
		}
	}

	func publish() {
		for continuation in continuations.values {
			continuation.yield(records)
		}
	}

	func removeContinuation(id: UUID) {
		continuations[id] = nil
	}

	func trimHistory() {
		let terminalRecords = records
			.filter { !$0.state.isActive }
			.sorted { ($0.completedAt ?? $0.submittedAt) > ($1.completedAt ?? $1.submittedAt) }
		guard terminalRecords.count > Self.historyLimit else { return }
		let retainedIDs = Set(terminalRecords.prefix(Self.historyLimit).map(\.id))
		records.removeAll { !$0.state.isActive && !retainedIDs.contains($0.id) }
	}
}
