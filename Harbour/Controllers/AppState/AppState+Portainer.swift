//
//  AppState+Portainer.swift
//  Harbour
//
//  Created by royal on 29/10/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonFoundation
import CoreSpotlight
import Foundation
import PortainerKit
import WidgetKit

// MARK: - AppState+PortainerActions

extension AppState {
	@discardableResult
	func switchPortainerServer(to serverURL: URL) -> Task<Void, Error> {
//		logger.notice("Switching Portainer server to \"\(serverURL.absoluteString, privacy: .sensitive(mask: .hash))\"")

		portainerServerSwitchTask?.cancel()
		let task = Task {
			defer { if !Task.isCancelled { self.portainerServerSwitchTask = nil } }

			let portainerStore = self.portainerStore
			do {
				guard !Task.isCancelled else { return }
				portainerStore.switchServer(to: serverURL)

				_ = try await portainerStore.refreshEndpoints().value
				try? await Task.sleep(for: .seconds(0.1))

				if portainerStore.selectedEndpoint != nil {
					portainerStore.refreshContainers()
				}

				portainerStore.refreshStacks()
			} catch {
				logger.error("Failed to switch Portainer server: \(error.localizedDescription, privacy: .public)")
				throw error
			}
		}
		portainerServerSwitchTask = task
		return task
	}
}

// MARK: - AppState+PortainerData

extension AppState {
	func onContainersChange(from previousContainers: [Container], to newContainers: [Container]) {
//		WidgetCenter.shared.reloadTimelines(ofKind: HarbourWidgetKind.containerStatus)

//		Task {
//			await NSUserActivity.deleteSavedUserActivities(withPersistentIdentifiers: [HarbourUserActivityIdentifier.containerDetails])
//		}

		guard !previousContainers.elementsEqual(newContainers, by: { $0.id == $1.id && $0.displayName == $1.displayName }) else { return }

		let endpointID = portainerStore.selectedEndpoint?.id
		let serverURL = portainerStore.serverURL
		indexInSpotlight {
			try? await SpotlightHelper.indexContainers(newContainers, endpointID: endpointID, serverURL: serverURL)
		}
	}

	func onStacksChange(from previousStacks: [Stack], to newStacks: [Stack]) {
//		Task {
//			WidgetCenter.shared.reloadTimelines(ofKind: HarbourWidgetKind.stackStatus)
//			await NSUserActivity.deleteSavedUserActivities(withPersistentIdentifiers: [HarbourUserActivityIdentifier.stackDetails])
//		}

		guard !previousStacks.elementsEqual(newStacks, by: { $0.id == $1.id && $0.name == $1.name }) else { return }

		let serverURL = portainerStore.serverURL
		indexInSpotlight {
			try? await SpotlightHelper.indexStacks(newStacks, serverURL: serverURL)
		}
	}

	/// Runs `operation` after the previously scheduled indexing finishes, so the index updates in order.
	private func indexInSpotlight(_ operation: @escaping @Sendable () async -> Void) {
		let previousTask = spotlightIndexingTask
		spotlightIndexingTask = Task.detached {
			await previousTask?.value
			await operation()
		}
	}
}
