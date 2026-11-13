//
//  RemovalConfirmationModifier.swift
//  Harbour
//
//  Created by royal on 13/11/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

// MARK: - View+RemovalConfirmation

extension View {
	/// Asks to confirm a removal in a dialog anchored to this view - attach it to the control triggering the removal.
	func removalConfirmation(
		_ title: Text,
		isPresented: Binding<Bool>,
		removeLabel: Text,
		message: Text? = nil,
		removeAction: @escaping () -> Void
	) -> some View {
		confirmationDialog(title, isPresented: isPresented, titleVisibility: .visible) {
			Button(role: .destructive) {
				Haptics.generateIfEnabled(.heavy)
				removeAction()
			} label: {
				removeLabel
			}

			Button("Generic.Cancel", role: .cancel) { }
		} message: {
			if let message {
				message
			}
		}
	}

	/// Adds a trailing swipe action removing this row, after confirming it in a dialog anchored to the row.
	func removeSwipeAction(
		_ title: Text,
		removeLabel: Text,
		message: Text? = nil,
		removeAction: @escaping () -> Void
	) -> some View {
		modifier(RemoveSwipeActionModifier(title: title, removeLabel: removeLabel, message: message, removeAction: removeAction))
	}
}

// MARK: - RemoveSwipeActionModifier

private struct RemoveSwipeActionModifier: ViewModifier {
	let title: Text
	let removeLabel: Text
	let message: Text?
	let removeAction: () -> Void

	@State private var isConfirmationPresented = false

	func body(content: Content) -> some View {
		content
			.swipeActions(edge: .trailing) {
				// Without the destructive role, which makes the list remove the row before it's confirmed
				Button {
					Haptics.generateIfEnabled(.warning)
					isConfirmationPresented = true
				} label: {
					Label("Generic.Remove", systemImage: SFSymbol.remove)
				}
				.tint(.red)
			}
			.removalConfirmation(
				title,
				isPresented: $isConfirmationPresented,
				removeLabel: removeLabel,
				message: message,
				removeAction: removeAction
			)
	}
}
