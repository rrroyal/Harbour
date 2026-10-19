//
//  ActionQueue+Presentation.swift
//  Harbour
//

import Foundation

extension ActionQueue.Progress.Phase {
	var localizedTitle: String {
		switch self {
		case .queued: String(localized: "ActionQueue.Phase.Queued")
		case .preparing: String(localized: "ActionQueue.Phase.Preparing")
		case .sendingRequest: String(localized: "ActionQueue.Phase.SendingRequest")
		case .waitingForResponse: String(localized: "ActionQueue.Phase.WaitingForResponse")
		case .receivingResponse: String(localized: "ActionQueue.Phase.ReceivingResponse")
		case .decodingResponse: String(localized: "ActionQueue.Phase.DecodingResponse")
		case .applyingResult: String(localized: "ActionQueue.Phase.ApplyingResult")
		case .complete: String(localized: "ActionQueue.Phase.Complete")
		}
	}
}

extension ActionQueue.State {
	var localizedTitle: String {
		switch self {
		case .queued: String(localized: "ActionQueue.State.Queued")
		case .running: String(localized: "ActionQueue.State.Running")
		case .success: String(localized: "ActionQueue.State.Success")
		case .failure: String(localized: "ActionQueue.State.Failure")
		case .interrupted: String(localized: "ActionQueue.State.Interrupted")
		}
	}
}

extension ActionQueue.Snapshot {
	/// Whether the state changed since `previous` - a retry failing with the same error is a change, too.
	func hasChanged(from previous: Self?) -> Bool {
		previous?.state != state || previous?.attemptID != attemptID
	}
}
