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
	private enum RestorationState {
		case notStarted
		case restoring(id: UUID, task: Task<[Record], Error>)
		case restored
	}

	private let executor: any ActionExecuting
	private let repository: Repository?
	private var operations: [Action.ID: (attemptID: UUID, operation: Operation)] = [:]
	private var tasks: [Action.ID: (attemptID: UUID, task: Task<Void, Never>)] = [:]
	private var continuations: [UUID: AsyncStream<[Snapshot]>.Continuation] = [:]
	private var records: [Record] = []
	private var restorationState = RestorationState.notStarted
	private var persistenceTask: Task<Void, Error>?

	init(executor: any ActionExecuting, modelContainer: ModelContainer? = nil) {
		self.executor = executor
		self.repository = modelContainer.map(Repository.init(modelContainer:))
	}

	/// Adds and starts an action.
	@discardableResult
	func submit(
		descriptor: Descriptor,
		operation: @escaping Operation
	) async throws -> Action.ID {
		try await restoreRecordsIfNeeded()
		let action = Action(descriptor: descriptor)
		let record = Record(action: action)
		records.append(record)
		operations[action.id] = (action.attemptID, operation)
		do {
			try await persistAndPublish()
		} catch {
			records.removeAll { $0.id == action.id && $0.attemptID == action.attemptID }
			if operations[action.id]?.attemptID == action.attemptID {
				operations[action.id] = nil
			}
			publish()
			try? await persistRecords()
			throw error
		}

		let task = Task { [weak self] in
			guard let self else { return }
			await self.execute(action)
		}
		if records.first(where: { $0.id == action.id && $0.attemptID == action.attemptID })?.state.isActive == true {
			tasks[action.id] = (action.attemptID, task)
		} else {
			task.cancel()
			operations[action.id] = nil
		}
		return action.id
	}

	/// Returns the latest immutable queue snapshots.
	func currentSnapshots() async throws -> [Snapshot] {
		try await restoreRecordsIfNeeded()
		return records.map { Snapshot($0) }
	}

	/// Produces queue snapshots whenever an action changes.
	func snapshots() async throws -> AsyncStream<[Snapshot]> {
		try await restoreRecordsIfNeeded()
		let id = UUID()
		let (stream, continuation) = AsyncStream.makeStream(
			of: [Snapshot].self,
			bufferingPolicy: .bufferingNewest(1)
		)
		continuations[id] = continuation
		continuation.yield(snapshotValues())
		continuation.onTermination = { [weak self] _ in
			Task { await self?.removeContinuation(id: id) }
		}
		return stream
	}

	/// Cancels an active action.
	func cancel(actionID: Action.ID) async {
		guard let record = records.first(where: { $0.id == actionID && $0.state.isActive }) else { return }
		await updateTerminalBestEffort(actionID: actionID, attemptID: record.attemptID) {
			$0.state = .interrupted(.init(
				description: String(localized: "ActionQueue.Error.Cancelled"),
				failureReason: nil
			))
			$0.completedAt = .now
		}
		if tasks[actionID]?.attemptID == record.attemptID {
			tasks[actionID]?.task.cancel()
		}
		await executor.cancel(actionID: actionID, attemptID: record.attemptID)
	}

	/// Removes a terminal action from the visible queue and history.
	func remove(actionID: Action.ID) async throws {
		try await restoreRecordsIfNeeded()
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return }
		records.remove(at: index)
		operations[actionID] = nil
		tasks[actionID] = nil
		try await persistAndPublish()
	}

	/// Hides a terminal action from user-facing queue surfaces while retaining its history.
	func archive(actionID: Action.ID, attemptID: UUID) async throws {
		guard let index = records.firstIndex(where: {
			$0.id == actionID && $0.attemptID == attemptID && !$0.state.isActive
		}) else { return }
		records[index].isVisible = false
		try await persistAndPublish()
	}

	/// Replaces a terminal action with a new attempt using updated metadata and work.
	@discardableResult
	func retry(
		actionID: Action.ID,
		descriptor: Descriptor,
		operation: @escaping Operation
	) async throws -> Action.ID? {
		try await restoreRecordsIfNeeded()
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return nil }
		let previousRecord = records[index]
		let attempt = records[index].attempt + 1
		let action = Action(id: actionID, attemptID: UUID(), descriptor: descriptor)
		records[index] = Record(action: action, attempt: attempt)
		operations[actionID] = (action.attemptID, operation)
		do {
			try await persistAndPublish()
		} catch {
			if let currentIndex = records.firstIndex(where: { $0.id == actionID && $0.attemptID == action.attemptID }) {
				records[currentIndex] = previousRecord
			}
			if operations[actionID]?.attemptID == action.attemptID {
				operations[actionID] = nil
			}
			publish()
			try? await persistRecords()
			throw error
		}

		let task = Task { [weak self] in
			guard let self else { return }
			await self.execute(action)
		}
		if records.first(where: { $0.id == action.id && $0.attemptID == action.attemptID })?.state.isActive == true {
			tasks[actionID] = (action.attemptID, task)
		} else {
			task.cancel()
			operations[actionID] = nil
		}
		return actionID
	}
}

private extension ActionQueue {
	func execute(_ action: Action) async {
		guard let operationEntry = operations[action.id], operationEntry.attemptID == action.attemptID else { return }
		defer { cleanup(action) }

		let context = ExecutionContext {
			try await self.markRunning(action)
		} progressHandler: { [weak self] progress in
			await self?.report(progress, for: action.id, attemptID: action.attemptID)
		}

		do {
			let result = try await executor.execute(action, context: context, operation: operationEntry.operation)
			await context.finishReporting()
			try Task.checkCancellation()
		await updateTerminalBestEffort(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .success
				$0.progress.phase = .complete
				$0.progress.fractionCompleted = 1
				$0.result = result
				$0.descriptor.recoveryData = nil
				$0.completedAt = .now
		}
			Task { [weak self] in
				do {
					try await Task.sleep(for: .seconds(5))
					try await self?.archive(actionID: action.id, attemptID: action.attemptID)
				} catch { }
			}
		} catch where error is CancellationError || (error as? URLError)?.code == .cancelled {
			await context.finishReporting()
				await updateTerminalBestEffort(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .interrupted(.init(
					description: String(localized: "ActionQueue.Error.Cancelled"),
					failureReason: nil
				))
				$0.completedAt = .now
				}
		} catch {
			await context.finishReporting()
			await updateTerminalBestEffort(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .failure(.init(error))
				$0.completedAt = .now
			}
		}
	}

	func report(_ progress: Progress, for actionID: Action.ID, attemptID: UUID) {
		guard let record = records.first(where: { $0.id == actionID && $0.attemptID == attemptID }), record.state.isActive else { return }
		updateInMemory(actionID: actionID, attemptID: attemptID) {
			$0.progress = progress
		}
		publish()
	}

	func updateInMemory(actionID: Action.ID, attemptID: UUID, mutation: (inout Record) -> Void) {
		guard let index = records.firstIndex(where: { $0.id == actionID }), records[index].attemptID == attemptID else { return }
		mutation(&records[index])
	}

	func updateAndPersist(
		actionID: Action.ID,
		attemptID: UUID,
		mutation: (inout Record) -> Void
	) async throws {
		guard let index = records.firstIndex(where: { $0.id == actionID }), records[index].attemptID == attemptID else { return }
		mutation(&records[index])
		try await persistAndPublish()
	}

	func updateTerminalBestEffort(
		actionID: Action.ID,
		attemptID: UUID,
		mutation: (inout Record) -> Void
	) async {
		updateInMemory(actionID: actionID, attemptID: attemptID, mutation: mutation)
		publish()
		do {
			try await persistRecords()
		} catch {
			schedulePersistenceRetry()
		}
	}

	func schedulePersistenceRetry() {
		Task { [weak self] in
			try? await Task.sleep(for: .seconds(2))
			try? await self?.persistRecords()
		}
	}

	func markRunning(_ action: Action) async throws {
		try Task.checkCancellation()
		guard records.first(where: { $0.id == action.id && $0.attemptID == action.attemptID })?.state == .queued else {
			throw CancellationError()
		}
		try await updateAndPersist(actionID: action.id, attemptID: action.attemptID) {
			$0.state = .running
			$0.startedAt = .now
			$0.progress.phase = .preparing
		}
	}

	func cleanup(_ action: Action) {
		if operations[action.id]?.attemptID == action.attemptID {
			operations[action.id] = nil
		}
		if tasks[action.id]?.attemptID == action.attemptID {
			tasks[action.id] = nil
		}
	}

	func persistAndPublish() async throws {
		trimHistory()
		try await persistRecords()
		publish()
	}

	func publish() {
		let snapshots = snapshotValues()
		for continuation in continuations.values {
			continuation.yield(snapshots)
		}
	}

	func removeContinuation(id: UUID) {
		continuations[id] = nil
	}

	func restoreRecordsIfNeeded() async throws {
		switch restorationState {
		case .restored:
			return
		case .notStarted:
			guard let repository else {
				restorationState = .restored
				return
			}
			let id = UUID()
			let task = Task { try await repository.restoreRecords() }
			restorationState = .restoring(id: id, task: task)
			try await finishRestoration(id: id, task: task)
		case .restoring(let id, let task):
			try await finishRestoration(id: id, task: task)
		}
	}

	func finishRestoration(id: UUID, task: Task<[Record], Error>) async throws {
		do {
			let restoredRecords = try await task.value
			guard case .restoring(let currentID, _) = restorationState, currentID == id else { return }
			records = restoredRecords
			trimHistory()
			restorationState = .restored
		} catch {
			if case .restoring(let currentID, _) = restorationState, currentID == id {
				restorationState = .notStarted
			}
			throw error
		}
	}

	func persistRecords() async throws {
		guard let repository else { return }
		let records = records
		let previousTask = persistenceTask
		let task = Task {
			if let previousTask {
				_ = await previousTask.result
			}
			try await repository.replaceRecords(with: records)
		}
		persistenceTask = task
		try await task.value
	}

	func trimHistory() {
		records = Self.recordsByTrimmingHistory(records)
	}

	func snapshotValues() -> [Snapshot] {
		records.map(Snapshot.init)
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
