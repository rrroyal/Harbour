//
//  AppState+ActionQueue.swift
//  Harbour
//

import Foundation

extension AppState {
	func observeActionQueue() async {
		var previousSnapshots: [ActionQueue.Snapshot] = []
		for await snapshots in await actionQueue.snapshots() {
			actionQueueSnapshots = snapshots
			if activeSceneIDs.isEmpty && !actionQueue.showsSystemProgress {
				let previousByID = Dictionary(uniqueKeysWithValues: previousSnapshots.map { ($0.id, $0.state) })
				for snapshot in snapshots where previousByID[snapshot.id]?.isActive == true && !snapshot.state.isActive {
					await NotificationHelper.scheduleNotification(for: snapshot)
				}
			}
			previousSnapshots = snapshots
		}
	}

	func actionSnapshot(id: ActionQueue.Action.ID) -> ActionQueue.Snapshot? {
		actionQueueSnapshots.first { $0.id == id }
	}

	var actionQueueToolbarSnapshot: ActionQueue.Snapshot? {
		actionQueueSnapshots.filter(\.state.isActive).max {
			($0.startedAt ?? $0.submittedAt) < ($1.startedAt ?? $1.submittedAt)
		}
	}

	func sceneDidBecomeActive(_ sceneID: UUID) {
		activeSceneIDs.insert(sceneID)
		lastActiveSceneID = sceneID
		notificationRevision += 1
	}

	func sceneDidResignActive(_ sceneID: UUID) {
		activeSceneIDs.remove(sceneID)
	}
}
