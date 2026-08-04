//
//  ActionQueue.swift
//  Harbour
//

import Foundation
import SwiftData

/// Executes and records user-initiated asynchronous actions.
actor ActionQueue {
	typealias Operation = @Sendable (ExecutionContext) async throws -> Data?
	private static let historyLimit = 10

	private let executor: any ActionExecuting
	private let repository: Repository?
	private var operations: [Action.ID: Operation] = [:]
	private var tasks: [Action.ID: Task<Void, Never>] = [:]
	private var continuations: [UUID: AsyncStream<[Snapshot]>.Continuation] = [:]
	private var records: [Record] = []
	private var didRestoreRecords = false
	private var persistenceTask: Task<Void, Never>?

	init(executor: any ActionExecuting, modelContainer: ModelContainer? = nil) {
		self.executor = executor
		self.repository = modelContainer.map(Repository.init(modelContainer:))
	}

	/// Adds and starts an action.
	@discardableResult
	func submit(
		descriptor: Descriptor,
		operation: @escaping Operation
	) async -> Action.ID {
		await restoreRecordsIfNeeded()
		let action = Action(descriptor: descriptor)
		let record = Record(action: action)
		records.append(record)
		operations[action.id] = operation
		persistAndPublish()
		await persistenceTask?.value

		let task = Task { [weak self] in
			guard let self else { return }
			await self.execute(action)
		}
		tasks[action.id] = task
		return action.id
	}

	/// Returns the latest immutable queue snapshots.
	func currentSnapshots() -> [Snapshot] {
		records.map { Snapshot($0) }
	}

	/// Produces queue snapshots whenever an action changes.
	func snapshots() async -> AsyncStream<[Snapshot]> {
		await restoreRecordsIfNeeded()
		let id = UUID()
		let (stream, continuation) = AsyncStream.makeStream(
			of: [Snapshot].self,
			bufferingPolicy: .bufferingNewest(1)
		)
		continuations[id] = continuation
		continuation.yield(currentSnapshots())
		continuation.onTermination = { [weak self] _ in
			Task { await self?.removeContinuation(id: id) }
		}
		return stream
	}

	/// Cancels an active action.
	func cancel(actionID: Action.ID) async {
		tasks[actionID]?.cancel()
		await executor.cancel(actionID: actionID)
	}

	/// Removes a terminal action from the visible queue and history.
	func remove(actionID: Action.ID) {
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return }
		records.remove(at: index)
		operations[actionID] = nil
		tasks[actionID] = nil
		persistAndPublish()
	}

	/// Hides a terminal action from user-facing queue surfaces while retaining its history.
	func archive(actionID: Action.ID) {
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return }
		records[index].isVisible = false
		persistAndPublish()
	}

	/// Replaces a terminal action with a new attempt using updated metadata and work.
	@discardableResult
	func retry(
		actionID: Action.ID,
		descriptor: Descriptor,
		operation: @escaping Operation
	) async -> Action.ID? {
		await restoreRecordsIfNeeded()
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return nil }
		let attempt = records[index].attempt + 1
		let action = Action(id: actionID, attemptID: UUID(), descriptor: descriptor)
		records[index] = Record(action: action, attempt: attempt)
		operations[actionID] = operation
		persistAndPublish()
		await persistenceTask?.value

		let task = Task { [weak self] in
			guard let self else { return }
			await self.execute(action)
		}
		tasks[actionID] = task
		return actionID
	}
}

private extension ActionQueue {
	func execute(_ action: Action) async {
		guard let operation = operations[action.id] else { return }
		update(actionID: action.id, attemptID: action.attemptID) {
			$0.state = .running
			$0.startedAt = .now
			$0.progress.phase = .preparing
		}

		let context = ExecutionContext { [weak self] progress in
			Task { await self?.report(progress, for: action.id, attemptID: action.attemptID) }
		}

		do {
			let result = try await executor.execute(action, context: context, operation: operation)
			try Task.checkCancellation()
			update(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .success
				$0.progress.phase = .complete
				$0.progress.fractionCompleted = 1
				$0.result = result
				$0.completedAt = .now
			}
			await persistenceTask?.value
			Task { [weak self] in
				try? await Task.sleep(for: .seconds(5))
				await self?.archive(actionID: action.id)
			}
		} catch is CancellationError {
			update(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .interrupted(.init(
					description: String(localized: "ActionQueue.Error.Cancelled"),
					failureReason: nil
				))
				$0.completedAt = .now
			}
			await persistenceTask?.value
		} catch {
			update(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .failure(.init(error))
				$0.completedAt = .now
			}
			await persistenceTask?.value
		}

		operations[action.id] = nil
		tasks[action.id] = nil
	}

	func report(_ progress: Progress, for actionID: Action.ID, attemptID: UUID) {
		update(actionID: actionID, attemptID: attemptID, persist: false) {
			$0.progress = progress
		}
	}

	func update(
		actionID: Action.ID,
		attemptID: UUID,
		persist: Bool = true,
		mutation: (inout Record) -> Void
	) {
		guard let index = records.firstIndex(where: { $0.id == actionID }), records[index].attemptID == attemptID else { return }
		mutation(&records[index])
		if persist {
			persistAndPublish()
		} else {
			publish()
		}
	}

	func persistAndPublish() {
		trimHistory()
		persistRecords()
		publish()
	}

	func publish() {
		let snapshots = currentSnapshots()
		for continuation in continuations.values {
			continuation.yield(snapshots)
		}
	}

	func removeContinuation(id: UUID) {
		continuations[id] = nil
	}

	func restoreRecordsIfNeeded() async {
		guard !didRestoreRecords else { return }
		didRestoreRecords = true
		guard let repository else { return }

		do {
			records = try await repository.fetchRecords()
			for index in records.indices where records[index].state.isActive {
				records[index].state = .interrupted(.init(
					description: String(localized: "ActionQueue.Error.Interrupted"),
					failureReason: String(localized: "ActionQueue.Error.Interrupted.Reason")
				))
				records[index].completedAt = .now
			}
			trimHistory()
			persistRecords()
		} catch {
			assertionFailure("Failed to restore ActionQueue: \(error)")
		}
	}

	func persistRecords() {
		guard let repository else { return }
		let records = records
		let previousTask = persistenceTask
		persistenceTask = Task {
			await previousTask?.value
			do {
				try await repository.replaceRecords(with: records)
			} catch {
				assertionFailure("Failed to persist ActionQueue: \(error)")
			}
		}
	}

	func trimHistory() {
		records = Self.recordsByTrimmingHistory(records)
	}

	static func recordsByTrimmingHistory(_ records: [Record]) -> [Record] {
		let terminalRecords = records
			.filter { !$0.state.isActive }
			.sorted { ($0.completedAt ?? $0.submittedAt) > ($1.completedAt ?? $1.submittedAt) }
		guard terminalRecords.count > Self.historyLimit else { return records }

		let retainedIDs = Set(terminalRecords.prefix(Self.historyLimit).map(\.id))
		return records.filter { $0.state.isActive || retainedIDs.contains($0.id) }
	}

}
