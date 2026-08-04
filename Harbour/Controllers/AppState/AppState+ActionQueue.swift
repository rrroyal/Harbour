//
//  AppState+ActionQueue.swift
//  Harbour
//

extension AppState {
	func observeActionQueue() async {
		for await snapshots in await portainerStore.actionQueue.snapshots() {
			actionQueueSnapshots = snapshots
		}
	}

	func actionSnapshot(id: ActionQueue.Action.ID) -> ActionQueue.Snapshot? {
		actionQueueSnapshots.first { $0.id == id }
	}

	var visibleActionQueueSnapshots: [ActionQueue.Snapshot] {
		actionQueueSnapshots.filter(\.isVisible)
	}
}
