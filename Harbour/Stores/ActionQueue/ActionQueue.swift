//
//  ActionQueue.swift
//  Harbour
//

import Foundation

/// Executes and records user-initiated asynchronous actions.
actor ActionQueue {
	typealias Operation = @Sendable (ExecutionContext) async throws -> Data?
	private static let historyLimit = 10

	private let executor: any ActionExecuting
	private let persistenceURL: URL
	private var operations: [Action.ID: Operation] = [:]
	private var tasks: [Action.ID: Task<Void, Never>] = [:]
	private var continuations: [UUID: AsyncStream<[Snapshot]>.Continuation] = [:]
	private var records: [Record]

	init(executor: any ActionExecuting, persistenceURL: URL? = nil) {
		self.executor = executor
		let persistenceURL = persistenceURL ?? Self.defaultPersistenceURL
		self.persistenceURL = persistenceURL
		self.records = Self.loadRecords(from: persistenceURL).filter(\.state.isActive)
		for index in records.indices where records[index].state.isActive {
			records[index].state = .interrupted(.init(
				description: String(localized: "ActionQueue.Error.Interrupted"),
				failureReason: String(localized: "ActionQueue.Error.Interrupted.Reason")
			))
			records[index].completedAt = .now
		}
		self.records = Self.recordsByTrimmingHistory(records)
		Self.persistActiveRecords(records, to: persistenceURL)
	}

	/// Adds and starts an action.
	@discardableResult
	func submit(
		descriptor: Descriptor,
		operation: @escaping Operation
	) async -> Action.ID {
		let action = Action(descriptor: descriptor)
		let record = Record(action: action)
		records.append(record)
		operations[action.id] = operation
		persistAndPublish()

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
	func snapshots() -> AsyncStream<[Snapshot]> {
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
		guard let index = records.firstIndex(where: { $0.id == actionID }), !records[index].state.isActive else { return nil }
		let attempt = records[index].attempt + 1
		let action = Action(id: actionID, attemptID: UUID(), descriptor: descriptor)
		records[index] = Record(action: action, attempt: attempt)
		operations[actionID] = operation
		persistAndPublish()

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
		} catch {
			update(actionID: action.id, attemptID: action.attemptID) {
				$0.state = .failure(.init(error))
				$0.completedAt = .now
			}
		}

		operations[action.id] = nil
		tasks[action.id] = nil
	}

	func report(_ progress: Progress, for actionID: Action.ID, attemptID: UUID) {
		update(actionID: actionID, attemptID: attemptID) {
			$0.progress = progress
		}
	}

	func update(actionID: Action.ID, attemptID: UUID, mutation: (inout Record) -> Void) {
		guard let index = records.firstIndex(where: { $0.id == actionID }), records[index].attemptID == attemptID else { return }
		mutation(&records[index])
		persistAndPublish()
	}

	func persistAndPublish() {
		trimHistory()
		Self.persistActiveRecords(records, to: persistenceURL)
		let snapshots = currentSnapshots()
		for continuation in continuations.values {
			continuation.yield(snapshots)
		}
	}

	func removeContinuation(id: UUID) {
		continuations[id] = nil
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

	static var defaultPersistenceURL: URL {
		let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
		return baseURL.appending(path: "ActionQueue.json")
	}

	static func loadRecords(from url: URL) -> [Record] {
		guard let data = try? Data(contentsOf: url) else { return [] }
		return (try? JSONDecoder().decode([Record].self, from: data)) ?? []
	}

	static func persistActiveRecords(_ records: [Record], to url: URL) {
		do {
			try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
			let data = try JSONEncoder().encode(records.filter(\.state.isActive))
			try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
		} catch {
			assertionFailure("Failed to persist ActionQueue: \(error)")
		}
	}
}
