//
//  ActionQueueTests.swift
//  HarbourTests
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
@testable import Harbour
import PortainerKit
import Synchronization
import Testing

// MARK: - ActionQueueTests

@Suite("ActionQueue", .timeLimit(.minutes(1)))
struct ActionQueueTests {
	private let descriptor = ActionQueue.Descriptor(kind: "test", title: "Test")

	@Test("A cancelled attempt finishing late can't overwrite its retry")
	func cancelledAttemptCannotOverwriteRetry() async throws {
		let queue = ActionQueue(executor: Executor())
		let firstGate = Gate()
		let secondGate = Gate()

		let actionID = await queue.submit(descriptor: descriptor) { _ in
			// Ignores cancellation, like a request that already reached the server
			await firstGate.wait()
			return nil
		}
		let firstAttempt = try #require(await snapshot(of: queue) { $0.state == .running })

		await queue.cancel(actionID: actionID)
		let retriedActionID = await queue.retry(actionID: actionID, descriptor: descriptor) { _ in
			await secondGate.wait()
			throw TestError()
		}
		#expect(retriedActionID == actionID)
		let secondAttempt = try #require(await snapshot(of: queue) {
			$0.attemptID != firstAttempt.attemptID && $0.state == .running
		})

		firstGate.open()
		try await Task.sleep(for: .milliseconds(200))
		let afterFirstFinished = try #require(await queue.currentSnapshots().first)
		#expect(afterFirstFinished.attemptID == secondAttempt.attemptID)
		#expect(afterFirstFinished.state == .running)

		secondGate.open()
		let finished = try #require(await snapshot(of: queue) { !$0.state.isActive })
		#expect(finished.attemptID == secondAttempt.attemptID)
		#expect(finished.attempt == 2)
		guard case .failure = finished.state else {
			Issue.record("Expected a failure, got \(finished.state)")
			return
		}
	}

	@Test("Snapshots carry whether the system presents progress", arguments: [false, true])
	func systemProgressIsRecorded(showsSystemProgress: Bool) async throws {
		let queue = ActionQueue(executor: Executor(showsSystemProgress: showsSystemProgress))
		await queue.submit(descriptor: descriptor) { _ in nil }
		let finished = try #require(await snapshot(of: queue) { !$0.state.isActive })
		#expect(finished.showsSystemProgress == showsSystemProgress)
	}

	@Test("Retries failing with the same error are changes")
	func retryWithSameStateIsChange() {
		let failure = ActionQueue.State.failure(.init(description: "Failed", failureReason: nil))
		var failed = ActionQueue.Snapshot(action: .init(descriptor: descriptor))
		failed.state = failure
		var retried = ActionQueue.Snapshot(action: .init(id: failed.id, descriptor: descriptor), attempt: 2)
		retried.state = failure

		#expect(retried.hasChanged(from: failed))
		#expect(failed.hasChanged(from: nil))
		#expect(!failed.hasChanged(from: failed))
	}

	@Test("Container operation titles survive dropping the action on success")
	func containerOperationTitles() {
		func descriptor(for operation: QueuedAction.ContainerOperation.Operation) -> ActionQueue.Descriptor {
			let action = QueuedAction.ContainerOperation(serverURL: nil, containerID: "id", name: "web", operation: operation)
			return .init(kind: action.kind, title: action.title, subtitle: action.name, action: nil)
		}

		let restart = descriptor(for: .execute(.restart))
		#expect(restart.runningTitle == ContainerAction.restart.indicatorLoadingTitle(containerName: "web"))
		#expect(restart.successTitle == ContainerAction.restart.indicatorSuccessTitle(containerName: "web"))
		#expect(restart.failureTitle == ContainerAction.restart.indicatorFailureTitle(containerName: "web"))

		let remove = descriptor(for: .remove)
		#expect(remove.successTitle == String(localized: "Indicators.Container.Remove.Success ContainerName:\("web")"))
		#expect(self.descriptor.runningTitle == nil)
	}
}

// MARK: - Helpers

private extension ActionQueueTests {
	struct TestError: Error { }

	struct Executor: ActionQueue.ActionExecuting {
		var showsSystemProgress = false

		func execute(
			_ action: ActionQueue.Action,
			context: ActionQueue.ExecutionContext,
			operation: @escaping ActionQueue.Operation
		) async throws -> QueuedActionOutput? {
			if showsSystemProgress {
				await context.reportSystemProgress()
			}
			try await context.start()
			return try await operation(context)
		}
	}

	/// Suspends work until opened - regardless of cancellation.
	final class Gate: Sendable {
		private struct State {
			var continuation: CheckedContinuation<Void, Never>?
			var isOpen = false
		}

		private let state = Mutex(State())

		func wait() async {
			await withCheckedContinuation { continuation in
				state.withLock { state in
					if state.isOpen {
						continuation.resume()
					} else {
						state.continuation = continuation
					}
				}
			}
		}

		func open() {
			state.withLock { state in
				state.isOpen = true
				state.continuation?.resume()
				state.continuation = nil
			}
		}
	}

	/// Waits for the first action to match `predicate`.
	func snapshot(
		of queue: ActionQueue,
		where predicate: (ActionQueue.Snapshot) -> Bool
	) async -> ActionQueue.Snapshot? {
		for await snapshots in await queue.snapshots() {
			if let snapshot = snapshots.first, predicate(snapshot) {
				return snapshot
			}
		}
		return nil
	}
}
