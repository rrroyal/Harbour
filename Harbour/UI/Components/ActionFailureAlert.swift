//
//  ActionFailureAlert.swift
//  Harbour
//

import SwiftUI

// MARK: - ActionFailureAlertViewModifier

/// Presents an alert describing why a queued action failed, offering to retry it.
private struct ActionFailureAlertViewModifier: ViewModifier {
	let title: LocalizedStringResource
	let failure: ActionQueue.Failure?
	let retryAction: (() -> Void)?

	@State private var isPresented: Bool

	init(title: LocalizedStringResource, failure: ActionQueue.Failure?, retryAction: (() -> Void)?) {
		self.title = title
		self.failure = failure
		self.retryAction = retryAction
		self._isPresented = .init(initialValue: failure != nil)
	}

	func body(content: Content) -> some View {
		content
			.alert(Text(title), isPresented: $isPresented, presenting: failure) { _ in
				if let retryAction {
					Button("Generic.TryAgain", action: retryAction)
				}
				// Not retrying by default - the action might have been cancelled on purpose
				Button("Generic.Cancel", role: .cancel) { }
					.keyboardShortcut(.defaultAction)
			} message: { failure in
				Text(failure.message)
			}
	}
}

// MARK: - View+actionFailureAlert

extension View {
	/// Presents an alert describing why a queued action failed.
	///
	/// - Parameters:
	///   - title: Title of the alert, describing what failed.
	///   - failure: Failure to present - the alert is presented once, when the view appears.
	///   - retryAction: Action retrying the failed action, if possible.
	func actionFailureAlert(
		_ title: LocalizedStringResource,
		failure: ActionQueue.Failure?,
		retryAction: (() -> Void)? = nil
	) -> some View {
		modifier(ActionFailureAlertViewModifier(title: title, failure: failure, retryAction: retryAction))
	}
}

// MARK: - ActionQueue.Failure+message

private extension ActionQueue.Failure {
	var message: String {
		// Errors often repeat their description as the failure reason
		guard let failureReason,
			  failureReason.trimmingCharacters(in: .whitespacesAndNewlines)
				.compare(description.trimmingCharacters(in: .whitespacesAndNewlines), options: [.caseInsensitive]) != .orderedSame else {
			return description
		}
		return "\(description)\n\n\(failureReason)"
	}
}
