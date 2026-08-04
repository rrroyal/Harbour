//
//  ActionQueue+Debug.swift
//  Harbour
//

import Foundation

extension ActionQueue {
	/// Submits a 30-second no-op request that reports deterministic request and response progress.
	@discardableResult
	func submitDebugRequest() async throws -> Action.ID {
		let descriptor = Descriptor(
			kind: Self.debugRequestKind,
			title: String(localized: "DebugView.ActionQueueSection.MockRequest.Title"),
			subtitle: String(localized: "DebugView.ActionQueueSection.MockRequest.Subtitle"),
			targetServerURL: nil,
			recoveryData: nil,
			successAction: .none,
			failureAction: .retryOperation
		)
		return try await submit(descriptor: descriptor, operation: Self.debugRequestOperation)
	}

	/// Retries a previously submitted debug request.
	@discardableResult
	func retryDebugRequest(actionID: Action.ID) async throws -> Action.ID? {
		guard let snapshot = try await currentSnapshots().first(where: { $0.id == actionID }),
			  snapshot.descriptor.kind == Self.debugRequestKind else { return nil }
		return try await retry(
			actionID: actionID,
			descriptor: snapshot.descriptor,
			operation: Self.debugRequestOperation
		)
	}
}

private extension ActionQueue {
	static let debugRequestOperation: Operation = { context in
		let totalStepCount = 60
		for step in 1...totalStepCount {
			try await Task.sleep(for: .seconds(1))
			try Task.checkCancellation()

			let fraction = Double(step) / Double(totalStepCount)
			let phase: Progress.Phase
			let request: Transfer?
			let response: Transfer?
			if step <= totalStepCount / 2 {
				phase = .sendingRequest
				let requestFraction = Double(step) / Double(totalStepCount / 2)
				request = .init(
					completedByteCount: Int64(step),
					expectedByteCount: Int64(totalStepCount / 2),
					fractionCompleted: requestFraction
				)
				response = nil
			} else {
				phase = .receivingResponse
				let responseStep = step - totalStepCount / 2
				request = .init(
					completedByteCount: Int64(totalStepCount / 2),
					expectedByteCount: Int64(totalStepCount / 2),
					fractionCompleted: 1
				)
				response = .init(
					completedByteCount: Int64(responseStep),
					expectedByteCount: Int64(totalStepCount / 2),
					fractionCompleted: Double(responseStep) / Double(totalStepCount / 2)
				)
			}

			context.report(.init(
				phase: phase,
				fractionCompleted: fraction,
				request: request,
				response: response
			))
		}
		return nil
	}
}
