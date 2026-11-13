//
//  RemovalConfirmationModifier.swift
//  Harbour
//
//  Created by royal on 13/11/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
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

	/// Asks to confirm removing the container, then removes it - attach it to the view presenting the container.
	func containerRemovalConfirmation(_ container: Binding<Container?>) -> some View {
		modifier(ContainerRemovalConfirmationModifier(container: container))
	}

	/// Asks to confirm removing the stack, then removes it - attach it to the view presenting the stack.
	func stackRemovalConfirmation(_ stack: Binding<Stack?>) -> some View {
		modifier(StackRemovalConfirmationModifier(stack: stack))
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

// MARK: - ContainerRemovalConfirmationModifier

private struct ContainerRemovalConfirmationModifier: ViewModifier {
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Binding var container: Container?

	func body(content: Content) -> some View {
		content
			.confirmationDialog(
				"ContainersView.RemoveContainerAlert.Title ContainerName:\(container?.displayName ?? container?.id ?? "")",
				item: $container,
				titleVisibility: .visible
			) { container in
				Button("ContainersView.RemoveContainerAlert.Remove", role: .destructive) {
					Haptics.generateIfEnabled(.heavy)
					sceneDelegate.removeContainer(container)
				}
				.tint(.red)

				Button("Generic.Cancel", role: .cancel) { }
			} message: { _ in
				// Read from the scene, as cells hosted outside of the view hierarchy have no `Preferences` environment object
				Text(sceneDelegate.preferences.containerRemoveVolumes ? "ContainersView.RemoveContainerAlert.Message.RemovingVolumes" : "ContainersView.RemoveContainerAlert.Message")
			}
	}
}

// MARK: - StackRemovalConfirmationModifier

private struct StackRemovalConfirmationModifier: ViewModifier {
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Binding var stack: Stack?

	func body(content: Content) -> some View {
		content
			.confirmationDialog(
				"StacksView.RemoveStackAlert.Title StackName:\(stack?.name ?? "")",
				item: $stack,
				titleVisibility: .visible
			) { stack in
				Button("StacksView.RemoveStackAlert.Remove", role: .destructive) {
					Haptics.generateIfEnabled(.heavy)
					sceneDelegate.removeStack(stack)
				}
				.tint(.red)

				Button("Generic.Cancel", role: .cancel) { }
			} message: { _ in
				Text("StacksView.RemoveStackAlert.Message")
			}
	}
}
