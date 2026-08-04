//
//  ActionQueue+SwiftData.swift
//  Harbour
//

import Foundation
import SwiftData

	extension ActionQueue {
	@ModelActor
	actor Repository {
		func restoreRecords() throws -> [Record] {
			let descriptor = FetchDescriptor<StoredActionQueueRecord>(
				sortBy: [SortDescriptor(\.submittedAt, order: .forward)]
			)
			let storedRecords = try modelContext.fetch(descriptor)
			let now = Date.now
			for stored in storedRecords where stored.isActive {
				stored.markInterrupted(at: now)
			}
			try modelContext.save()
			return storedRecords.map(Record.init)
		}

		func replaceRecords(with records: [Record]) throws {
			do {
				let storedRecords = try modelContext.fetch(FetchDescriptor<StoredActionQueueRecord>())
				var storedByID = Dictionary(uniqueKeysWithValues: storedRecords.map { ($0.id, $0) })
				for record in records {
					if let stored = storedByID.removeValue(forKey: record.id) {
						stored.update(with: record)
					} else {
						modelContext.insert(StoredActionQueueRecord(record))
					}
				}
				for staleRecord in storedByID.values {
					modelContext.delete(staleRecord)
				}
				try modelContext.save()
			} catch {
				modelContext.rollback()
				throw error
			}
		}
	}
}

private extension StoredActionQueueRecord {
	convenience init(_ record: ActionQueue.Record) {
		let fields = Fields(record)
		self.init(
			id: record.id,
			attemptID: fields.attemptID,
			attempt: fields.attempt,
			kind: fields.kind,
			title: fields.title,
			subtitle: fields.subtitle,
			targetServerURL: fields.targetServerURL,
			recoveryData: fields.recoveryData,
			successAction: fields.successAction,
			failureAction: fields.failureAction,
			state: fields.state,
			failureDescription: fields.failureDescription,
			failureReason: fields.failureReason,
			progressPhase: fields.progressPhase,
			fractionCompleted: fields.fractionCompleted,
			requestCompletedByteCount: fields.requestCompletedByteCount,
			requestExpectedByteCount: fields.requestExpectedByteCount,
			requestFractionCompleted: fields.requestFractionCompleted,
			responseCompletedByteCount: fields.responseCompletedByteCount,
			responseExpectedByteCount: fields.responseExpectedByteCount,
			responseFractionCompleted: fields.responseFractionCompleted,
			result: fields.result,
			submittedAt: fields.submittedAt,
			startedAt: fields.startedAt,
			completedAt: fields.completedAt,
			isVisible: fields.isVisible,
			isActive: fields.isActive
		)
	}

	func update(with record: ActionQueue.Record) {
		let fields = Fields(record)
		update(
			attemptID: fields.attemptID,
			attempt: fields.attempt,
			kind: fields.kind,
			title: fields.title,
			subtitle: fields.subtitle,
			targetServerURL: fields.targetServerURL,
			recoveryData: fields.recoveryData,
			successAction: fields.successAction,
			failureAction: fields.failureAction,
			state: fields.state,
			failureDescription: fields.failureDescription,
			failureReason: fields.failureReason,
			progressPhase: fields.progressPhase,
			fractionCompleted: fields.fractionCompleted,
			requestCompletedByteCount: fields.requestCompletedByteCount,
			requestExpectedByteCount: fields.requestExpectedByteCount,
			requestFractionCompleted: fields.requestFractionCompleted,
			responseCompletedByteCount: fields.responseCompletedByteCount,
			responseExpectedByteCount: fields.responseExpectedByteCount,
			responseFractionCompleted: fields.responseFractionCompleted,
			result: fields.result,
			submittedAt: fields.submittedAt,
			startedAt: fields.startedAt,
			completedAt: fields.completedAt,
			isVisible: fields.isVisible,
			isActive: fields.isActive
		)
	}

	struct Fields {
		let attemptID: UUID
		let attempt: Int
		let kind: String
		let title: String
		let subtitle: String?
		let targetServerURL: URL?
		let recoveryData: Data?
		let successAction: String
		let failureAction: String
		let state: String
		let failureDescription: String?
		let failureReason: String?
		let progressPhase: String
		let fractionCompleted: Double?
		let requestCompletedByteCount: Int64?
		let requestExpectedByteCount: Int64?
		let requestFractionCompleted: Double?
		let responseCompletedByteCount: Int64?
		let responseExpectedByteCount: Int64?
		let responseFractionCompleted: Double?
		let result: Data?
		let submittedAt: Date
		let startedAt: Date?
		let completedAt: Date?
		let isVisible: Bool
		let isActive: Bool

		init(_ record: ActionQueue.Record) {
			let failure: ActionQueue.Failure? = switch record.state {
			case .failure(let failure), .interrupted(let failure): failure
			case .queued, .running, .success: nil
			}
			let state: String = switch record.state {
			case .queued: "queued"
			case .running: "running"
			case .success: "success"
			case .failure: "failure"
			case .interrupted: "interrupted"
			}

			self.attemptID = record.attemptID
			self.attempt = record.attempt
			self.kind = record.descriptor.kind
			self.title = record.descriptor.title
			self.subtitle = record.descriptor.subtitle
			self.targetServerURL = record.descriptor.targetServerURL
			self.recoveryData = record.descriptor.recoveryData
			self.successAction = record.descriptor.successAction.rawValue
			self.failureAction = record.descriptor.failureAction.rawValue
			self.state = state
			self.failureDescription = failure?.description
			self.failureReason = failure?.failureReason
			self.progressPhase = record.progress.phase.rawValue
			self.fractionCompleted = record.progress.fractionCompleted
			self.requestCompletedByteCount = record.progress.request?.completedByteCount
			self.requestExpectedByteCount = record.progress.request?.expectedByteCount
			self.requestFractionCompleted = record.progress.request?.fractionCompleted
			self.responseCompletedByteCount = record.progress.response?.completedByteCount
			self.responseExpectedByteCount = record.progress.response?.expectedByteCount
			self.responseFractionCompleted = record.progress.response?.fractionCompleted
			self.result = record.result
			self.submittedAt = record.submittedAt
			self.startedAt = record.startedAt
			self.completedAt = record.completedAt
			self.isVisible = record.isVisible
			self.isActive = record.state.isActive
		}
	}
}

private extension ActionQueue.Record {
	init(_ stored: StoredActionQueueRecord) {
		let failure = ActionQueue.Failure(
			description: stored.failureDescription ?? String(localized: "Indicators.Error"),
			failureReason: stored.failureReason
		)
		let state: ActionQueue.State = switch stored.state {
		case "queued": .queued
		case "running": .running
		case "success": .success
		case "failure": .failure(failure)
		default: .interrupted(failure)
		}
		let request: ActionQueue.Transfer? = stored.requestCompletedByteCount.map {
			.init(
				completedByteCount: $0,
				expectedByteCount: stored.requestExpectedByteCount,
				fractionCompleted: stored.requestFractionCompleted
			)
		}
		let response: ActionQueue.Transfer? = stored.responseCompletedByteCount.map {
			.init(
				completedByteCount: $0,
				expectedByteCount: stored.responseExpectedByteCount,
				fractionCompleted: stored.responseFractionCompleted
			)
		}

		self.init(
			id: stored.id,
			attemptID: stored.attemptID,
			attempt: stored.attempt,
			descriptor: .init(
				kind: stored.kind,
				title: stored.title,
				subtitle: stored.subtitle,
				targetServerURL: stored.targetServerURL,
				recoveryData: stored.recoveryData,
				successAction: .init(rawValue: stored.successAction) ?? .none,
				failureAction: .init(rawValue: stored.failureAction) ?? .none
			),
			state: state,
			progress: .init(
				phase: .init(rawValue: stored.progressPhase) ?? .queued,
				fractionCompleted: stored.fractionCompleted,
				request: request,
				response: response
			),
			result: stored.result,
			submittedAt: stored.submittedAt,
			startedAt: stored.startedAt,
			completedAt: stored.completedAt,
			isVisible: stored.isVisible
		)
	}
}
