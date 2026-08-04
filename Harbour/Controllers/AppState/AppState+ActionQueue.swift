//
//  AppState+ActionQueue.swift
//  Harbour
//

extension AppState {
	func observeActionQueue() async {
		var previousSnapshots: [ActionQueue.Snapshot] = []
		for await snapshots in await portainerStore.actionQueue.snapshots() {
			actionQueueSnapshots = snapshots
			if activeSceneCount == 0 {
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

	var visibleActionQueueSnapshots: [ActionQueue.Snapshot] {
		actionQueueSnapshots.filter(\.isVisible)
	}

	func sceneDidBecomeActive() {
		activeSceneCount += 1
	}

	func sceneDidResignActive() {
		activeSceneCount = max(activeSceneCount - 1, 0)
	}
}
