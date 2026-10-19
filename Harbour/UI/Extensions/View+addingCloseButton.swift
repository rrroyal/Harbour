//
//  View+addingCloseButton.swift
//  Harbour
//
//  Created by royal on 15/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

// MARK: - View+addingCloseButton

extension View {
	@ViewBuilder
	func addingCloseButton(dismissAction: (() -> Void)? = nil) -> some View {
		self
			.modifier(AddingCloseButtonViewModifier(dismissAction: dismissAction))
	}

	/// Adds a close button that asks before discarding changes, and prevents swiping the sheet away while there are changes.
	func addingCloseButton(hasChanges: Bool) -> some View {
		modifier(DiscardingChangesCloseButtonViewModifier(hasChanges: hasChanges))
	}
}

// MARK: - DiscardingChangesCloseButtonViewModifier

private struct DiscardingChangesCloseButtonViewModifier: ViewModifier {
	@Environment(\.dismiss) private var dismiss
	@State private var isDiscardConfirmationPresented = false
	let hasChanges: Bool

	func body(content: Content) -> some View {
		content
			.addingCloseButton {
				if hasChanges {
					Haptics.generateIfEnabled(.warning)
					isDiscardConfirmationPresented = true
				} else {
					dismiss()
				}
			}
			.interactiveDismissDisabled(hasChanges)
			.confirmationDialog(
				"Generic.DiscardChanges.Title",
				isPresented: $isDiscardConfirmationPresented,
				titleVisibility: .visible
			) {
				Button("Generic.DiscardChanges", role: .destructive) {
					Haptics.generateIfEnabled(.heavy)
					dismiss()
				}

				Button("Generic.Cancel", role: .cancel) { }
			} message: {
				Text("Generic.DiscardChanges.Message")
			}
	}
}

// MARK: - AddingCloseButtonViewModifier

private struct AddingCloseButtonViewModifier: ViewModifier {
	@Environment(\.dismiss) private var defaultDismiss
	var dismissAction: (() -> Void)?

	func body(content: Content) -> some View {
		content
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					#if os(iOS)
					CloseButton(style: .circleButton) {
						if let dismissAction {
							dismissAction()
						} else {
//							Haptics.generateIfEnabled(.buttonPress)
							defaultDismiss()
						}
					}
					#elseif os(macOS)
					CloseButton(style: .text) {
						if let dismissAction {
							dismissAction()
						} else {
//							Haptics.generateIfEnabled(.buttonPress)
							defaultDismiss()
						}
					}
					#endif
				}
			}
	}
}
