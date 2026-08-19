//
//  ActionQueue.swift
//  Harbour
//

import Foundation

/// Executes and records user-initiated asynchronous actions for the lifetime of the process.
actor ActionQueue {
	typealias Operation = @Sendable (ExecutionContext) async throws -> Data?
	private static let historyLimit = 10

	private let executor: any ActionExecuting
	private var operations: [Action.ID: (attemptID: UUID, operation: Operation)] = [:]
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
		let action = Action(
			descriptor: descriptor,
			showsSystemProgress: executor.showsSystemProgress
		)
		records.append(Record(action: action))
		operations[action.id] = (action.attemptID, operation)
		trimHistory()
		publish()
		start(action)
		return action.id
	}

	/// Returns the latest immutable queue snapshots.
	func currentSnapshots() -> [Snapshot] {
		snapshotValues()
	}

	/// Produces queue snapshots whenever an action changes.
	func snapshots() -> AsyncStream<[Snapshot]> {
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
		await executor.cancel(actionID: actionID, attemptID: record.attemptID)
	}

	/// Removes a terminal action from history.
	func remove(actionID: Action.ID) {
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return }
		records.remove(at: index)
		operations[actionID] = nil
		tasks[actionID] = nil
		publish()
	}

	/// Hides a terminal action from transient presentation while retaining its history.
	func archive(actionID: Action.ID, attemptID: UUID) {
		guard let index = records.firstIndex(where: {
			$0.id == actionID && $0.attemptID == attemptID && !$0.state.isActive
		}) else { return }
		records[index].isVisible = false
		publish()
	}

	/// Replaces a terminal action with a new attempt using updated metadata and work.
	@discardableResult
	func retry(
		actionID: Action.ID,
		descriptor: Descriptor,
		operation: @escaping Operation
	) -> Action.ID? {
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return nil }
		let action = Action(
			id: actionID,
			attemptID: UUID(),
			descriptor: descriptor,
			showsSystemProgress: executor.showsSystemProgress
		)
		records[index] = Record(action: action, attempt: records[index].attempt + 1)
		operations[actionID] = (action.attemptID, operation)
		publish()
		start(action)
		return actionID
	}
}

private extension ActionQueue {
	func start(_ action: Action) {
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
	}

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
			updateTerminal(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .success
				$0.progress.phase = .complete
				$0.progress.fractionCompleted = 1
				$0.result = result
				$0.descriptor.recoveryData = nil
				$0.completedAt = .now
			}
			Task { [weak self] in
				try? await Task.sleep(for: .seconds(5))
				await self?.archive(actionID: action.id, attemptID: action.attemptID)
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
		if operations[action.id]?.attemptID == action.attemptID {
			operations[action.id] = nil
		}
		if tasks[action.id]?.attemptID == action.attemptID {
			tasks[action.id] = nil
		}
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

	func trimHistory() {
		let terminalRecords = records
			.filter { !$0.state.isActive }
			.sorted { ($0.completedAt ?? $0.submittedAt) > ($1.completedAt ?? $1.submittedAt) }
		guard terminalRecords.count > Self.historyLimit else { return }
		let retainedIDs = Set(terminalRecords.prefix(Self.historyLimit).map(\.id))
		records.removeAll { !$0.state.isActive && !retainedIDs.contains($0.id) }
	}

	func snapshotValues() -> [Snapshot] {
		records.map(Snapshot.init)
	}
}
