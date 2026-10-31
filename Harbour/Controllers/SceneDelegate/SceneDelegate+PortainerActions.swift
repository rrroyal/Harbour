//
//  SceneDelegate+PortainerActions.swift
//  Harbour
//
//  Created by royal on 26/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import Foundation
import PortainerKit

// MARK: - SceneDelegate+ExecutedContainerAction

extension SceneDelegate {
	struct ExecutedContainerAction: Equatable {
		let containerID: Container.ID
		/// Distinguishes repeated executions on the same container.
		let id = UUID()
	}
}

// MARK: - SceneDelegate+PortainerActions

extension SceneDelegate {
	/// Queues `action` on `container`, so that it finishes even if the app goes to the background.
	func executeContainerAction(_ action: ContainerAction, on container: Container) {
		Haptics.generateIfEnabled(.medium)
		submit(.containerOperation(.init(
			serverURL: portainerStore.serverURL,
			containerID: container.id,
			name: container.displayName ?? container.id,
			operation: .execute(action)
		)))
	}

	/// Asks to confirm removing `container`, then removes it.
	func confirmRemovingContainer(_ container: Container) {
		Haptics.generateIfEnabled(.warning)
		containerToRemove = container
	}

	func removeContainer(_ container: Container) {
		submit(.containerOperation(.init(
			serverURL: portainerStore.serverURL,
			containerID: container.id,
			name: container.displayName ?? container.id,
			operation: .remove
		)))
	}

	/// Starts or stops `stack`.
	func setStackState(_ stack: Stack, started: Bool) {
		Haptics.generateIfEnabled(.light)
		submit(.stackOperation(.init(
			serverURL: portainerStore.serverURL,
			stackID: stack.id,
			endpointID: stack.endpointID,
			name: stack.name,
			operation: started ? .start : .stop
		)))
	}

	/// Asks to confirm removing `stack`, then removes it.
	func confirmRemovingStack(_ stack: Stack) {
		Haptics.generateIfEnabled(.warning)
		stackToRemove = stack
	}

	func removeStack(_ stack: Stack) {
		submit(.stackOperation(.init(
			serverURL: portainerStore.serverURL,
			stackID: stack.id,
			endpointID: stack.endpointID,
			name: stack.name,
			operation: .remove
		)))
	}

	/// Updates this scene after a queued operation succeeded.
	func onQueuedOperationCompleted(_ output: QueuedActionOutput) {
		switch output {
		case .containerOperation(let action):
			switch action.operation {
			case .execute:
				lastExecutedContainerAction = .init(containerID: action.containerID)
			case .remove:
				if navigationState.containers.selection?.id == action.containerID {
					navigate(to: .containers)
				}
			}
		case .stackOperation(let action):
			if action.operation == .remove && navigationState.stacks.selection?.stackID == action.stackID.description {
				navigate(to: .stacks)
			}
		case .stack:
			break
		}
	}
}

private extension SceneDelegate {
	func submit(_ action: QueuedAction) {
		Task {
			do {
				try await appState.submitAction(action)
			} catch {
				handleError(error)
			}
		}
	}
}
