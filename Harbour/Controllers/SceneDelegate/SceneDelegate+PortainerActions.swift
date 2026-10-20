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
		let action: ContainerAction
		/// Distinguishes repeated executions of the same action.
		let id = UUID()
	}
}

// MARK: - SceneDelegate+PortainerActions

extension SceneDelegate {
	/// Executes `action` on `container`, presenting its progress, and refreshes the container once it's done.
	func executeContainerAction(_ action: ContainerAction, on container: Container) {
		Haptics.generateIfEnabled(.medium)

		let containerName = container.displayName ?? container.id
		presentIndicator(.containerActionExecute(containerName: containerName, containerAction: action, state: .loading))

		Task {
			do {
				try await portainerStore.execute(action, on: container.id)
				presentIndicator(.containerActionExecute(containerName: containerName, containerAction: action, state: .success))
				portainerStore.refreshContainers(ids: [container.id])
				lastExecutedContainerAction = .init(containerID: container.id, action: action)
			} catch {
				presentIndicator(.containerActionExecute(containerName: containerName, containerAction: action, state: .failure(error)))
				handleError(error, showIndicator: false)
			}
		}
	}

	/// Asks to confirm removing `container`, then removes it.
	func confirmRemovingContainer(_ container: Container) {
		Haptics.generateIfEnabled(.warning)
		containerToRemove = container
	}

	func removeContainer(_ container: Container) {
		Task {
			do {
				presentIndicator(.containerRemove(containerName: container.displayName ?? container.id, state: .loading))

				try await portainerStore.removeContainer(containerID: container.id, force: true)
				presentIndicator(.containerRemove(containerName: container.displayName ?? container.id, state: .success))

				if navigationState.containers.selection?.id == container.id {
					navigate(to: .containers)
				}
			} catch {
				presentIndicator(.containerRemove(containerName: container.displayName ?? container.id, state: .failure(error)))
				handleError(error, showIndicator: false)
			}
		}
	}

	func removeStack(_ stack: Stack) {
		Task {
			do {
				presentIndicator(.stackRemove(stackName: stack.name, state: .loading))

				try await portainerStore.removeStack(stackID: stack.id, endpointID: stack.endpointID)
				portainerStore.refreshStacks()
				presentIndicator(.stackRemove(stackName: stack.name, state: .success))

				if navigationState.stacks.selection?.stackID == stack.id.description {
					navigate(to: .stacks)
				}
			} catch {
				presentIndicator(.stackRemove(stackName: stack.name, state: .failure(error)))
				handleError(error, showIndicator: false)
			}
		}
	}
}
