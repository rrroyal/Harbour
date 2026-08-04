//
//  StoredActionQueueRecord.swift
//  Harbour
//

import Foundation
import SwiftData

@Model
final class StoredActionQueueRecord: Identifiable {
	@Attribute(.unique)
	var id: UUID
	var attemptID: UUID
	var attempt: Int

	var kind: String
	var title: String
	var subtitle: String?
	var targetServerURL: URL?
	@Attribute(.externalStorage) var recoveryData: Data?
	var successAction: String
	var failureAction: String

	var state: String
	var failureDescription: String?
	var failureReason: String?

	var progressPhase: String
	var fractionCompleted: Double?
	var requestCompletedByteCount: Int64?
	var requestExpectedByteCount: Int64?
	var requestFractionCompleted: Double?
	var responseCompletedByteCount: Int64?
	var responseExpectedByteCount: Int64?
	var responseFractionCompleted: Double?

	@Attribute(.externalStorage) var result: Data?
	var submittedAt: Date
	var startedAt: Date?
	var completedAt: Date?
	var isVisible: Bool
	var isActive: Bool

	init(
		id: UUID,
		attemptID: UUID,
		attempt: Int,
		kind: String,
		title: String,
		subtitle: String?,
		targetServerURL: URL?,
		recoveryData: Data?,
		successAction: String,
		failureAction: String,
		state: String,
		failureDescription: String?,
		failureReason: String?,
		progressPhase: String,
		fractionCompleted: Double?,
		requestCompletedByteCount: Int64?,
		requestExpectedByteCount: Int64?,
		requestFractionCompleted: Double?,
		responseCompletedByteCount: Int64?,
		responseExpectedByteCount: Int64?,
		responseFractionCompleted: Double?,
		result: Data?,
		submittedAt: Date,
		startedAt: Date?,
		completedAt: Date?,
		isVisible: Bool,
		isActive: Bool
	) {
		self.id = id
		self.attemptID = attemptID
		self.attempt = attempt
		self.kind = kind
		self.title = title
		self.subtitle = subtitle
		self.targetServerURL = targetServerURL
		self.recoveryData = recoveryData
		self.successAction = successAction
		self.failureAction = failureAction
		self.state = state
		self.failureDescription = failureDescription
		self.failureReason = failureReason
		self.progressPhase = progressPhase
		self.fractionCompleted = fractionCompleted
		self.requestCompletedByteCount = requestCompletedByteCount
		self.requestExpectedByteCount = requestExpectedByteCount
		self.requestFractionCompleted = requestFractionCompleted
		self.responseCompletedByteCount = responseCompletedByteCount
		self.responseExpectedByteCount = responseExpectedByteCount
		self.responseFractionCompleted = responseFractionCompleted
		self.result = result
		self.submittedAt = submittedAt
		self.startedAt = startedAt
		self.completedAt = completedAt
		self.isVisible = isVisible
		self.isActive = isActive
	}

	// swiftlint:disable:next function_parameter_count
	func update(
		attemptID: UUID,
		attempt: Int,
		kind: String,
		title: String,
		subtitle: String?,
		targetServerURL: URL?,
		recoveryData: Data?,
		successAction: String,
		failureAction: String,
		state: String,
		failureDescription: String?,
		failureReason: String?,
		progressPhase: String,
		fractionCompleted: Double?,
		requestCompletedByteCount: Int64?,
		requestExpectedByteCount: Int64?,
		requestFractionCompleted: Double?,
		responseCompletedByteCount: Int64?,
		responseExpectedByteCount: Int64?,
		responseFractionCompleted: Double?,
		result: Data?,
		submittedAt: Date,
		startedAt: Date?,
		completedAt: Date?,
		isVisible: Bool,
		isActive: Bool
	) {
		self.attemptID = attemptID
		self.attempt = attempt
		self.kind = kind
		self.title = title
		self.subtitle = subtitle
		self.targetServerURL = targetServerURL
		self.recoveryData = recoveryData
		self.successAction = successAction
		self.failureAction = failureAction
		self.state = state
		self.failureDescription = failureDescription
		self.failureReason = failureReason
		self.progressPhase = progressPhase
		self.fractionCompleted = fractionCompleted
		self.requestCompletedByteCount = requestCompletedByteCount
		self.requestExpectedByteCount = requestExpectedByteCount
		self.requestFractionCompleted = requestFractionCompleted
		self.responseCompletedByteCount = responseCompletedByteCount
		self.responseExpectedByteCount = responseExpectedByteCount
		self.responseFractionCompleted = responseFractionCompleted
		self.result = result
		self.submittedAt = submittedAt
		self.startedAt = startedAt
		self.completedAt = completedAt
		self.isVisible = isVisible
		self.isActive = isActive
	}

	func markInterrupted(at date: Date) {
		state = "interrupted"
		failureDescription = String(localized: "ActionQueue.Error.Interrupted")
		failureReason = String(localized: "ActionQueue.Error.Interrupted.Reason")
		completedAt = date
		isActive = false
	}
}
