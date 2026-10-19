//
//  ActionErrorSection.swift
//  Harbour
//

import SwiftUI

struct ActionErrorSection: View {
	let failure: ActionQueue.Failure

	var body: some View {
		Section {
			Label {
				VStack(alignment: .leading, spacing: 4) {
					Text(failure.description)
					if let failureReason = failure.failureReason {
						Text(failureReason)
							.foregroundStyle(.secondary)
					}
				}
			} icon: {
				Image(systemName: SFSymbol.error)
					.foregroundStyle(.red)
					.accessibilityHidden(true)
			}
			.listRowBackground(Color.red.opacity(0.1))
		} header: {
			Text("ActionQueue.Error.Title")
		}
	}
}
