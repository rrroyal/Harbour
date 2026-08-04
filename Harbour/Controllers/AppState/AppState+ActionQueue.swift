//
//  AppState+ActionQueue.swift
//  Harbour
//

import Foundation

extension AppState {
	func observeActionQueue() async {
		do {
			var isFirstEmission = true
			var previousSnapshots: [ActionQueue.Snapshot] = []
			for await snapshots in try await portainerStore.actionQueue.snapshots() {
				actionQueueSnapshots = snapshots
				if isFirstEmission {
					isFirstEmission = false
					isActionQueueRestored = true
					notificationRevision += 1
					previousSnapshots = snapshots
					continue
				}
				if activeSceneIDs.isEmpty {
					let previousByID = Dictionary(uniqueKeysWithValues: previousSnapshots.map { ($0.id, $0.state) })
					for snapshot in snapshots where previousByID[snapshot.id]?.isActive == true && !snapshot.state.isActive {
						await NotificationHelper.scheduleNotification(for: snapshot)
					}
				}
				previousSnapshots = snapshots
			}
		} catch {
			logger.error("Failed to observe ActionQueue: \(error.localizedDescription, privacy: .public)")
		}
	}

	func actionSnapshot(id: ActionQueue.Action.ID) -> ActionQueue.Snapshot? {
		actionQueueSnapshots.first { $0.id == id }
	}

	var visibleActionQueueSnapshots: [ActionQueue.Snapshot] {
		actionQueueSnapshots.filter(\.isVisible)
	}

	var actionHistorySnapshots: [ActionQueue.Snapshot] {
		actionQueueSnapshots
			.filter { !$0.state.isActive }
			.sorted { ($0.completedAt ?? $0.submittedAt) > ($1.completedAt ?? $1.submittedAt) }
	}

	var actionQueueToolbarSnapshot: ActionQueue.Snapshot? {
		actionQueueSnapshots.max {
			let lhsDate = $0.completedAt ?? $0.startedAt ?? $0.submittedAt
			let rhsDate = $1.completedAt ?? $1.startedAt ?? $1.submittedAt
			return lhsDate < rhsDate
		}
	}

	func sceneDidBecomeActive(_ sceneID: UUID) {
		activeSceneIDs.insert(sceneID)
		notificationRevision += 1
	}

	func sceneDidResignActive(_ sceneID: UUID) {
		activeSceneIDs.remove(sceneID)
	}
}
