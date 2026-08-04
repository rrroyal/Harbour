//
//  SceneDelegate+ActionQueue.swift
//  Harbour
//

import Foundation
import PortainerKit

extension SceneDelegate {
	func onActionQueueSnapshotsChange(
		from previousSnapshots: [ActionQueue.Snapshot],
		to snapshots: [ActionQueue.Snapshot]
	) {
		let previousByID = Dictionary(uniqueKeysWithValues: previousSnapshots.map { ($0.id, $0) })
		for snapshot in snapshots where snapshot.isVisible {
			let previousState = previousByID[snapshot.id]?.state
			guard previousState != snapshot.state else { continue }
			presentAction(snapshot)
		}
	}

	func openActionEditor(_ snapshot: ActionQueue.Snapshot) {
		Task { @MainActor in
			guard await switchToTargetServerIfNeeded(for: snapshot) else { return }
			presentActionEditor(snapshot)
		}
	}

	func openCompletedAction(_ snapshot: ActionQueue.Snapshot) {
		Task { @MainActor in
			guard await switchToTargetServerIfNeeded(for: snapshot) else { return }
			presentCompletedAction(snapshot)
		}
	}

	private func presentActionEditor(_ snapshot: ActionQueue.Snapshot) {
		guard let recoveryData = snapshot.descriptor.recoveryData,
			  let draft = try? JSONDecoder().decode(StackActionDraft.self, from: recoveryData) else { return }

		let failure: ActionQueue.Failure? = switch snapshot.state {
		case .failure(let failure), .interrupted(let failure): failure
		case .queued, .running, .success: nil
		}
		isActionQueueSheetPresented = false
		lastActionEditorID = snapshot.id
		actionEditorSheet = .init(id: snapshot.id, draft: draft, failure: failure)
	}

	func onActionEditorDismissed() {
		guard let lastActionEditorID,
			  let snapshot = appState.actionSnapshot(id: lastActionEditorID),
			  snapshot.state.isActive else { return }
		presentIndicator(.queuedAction(snapshot: snapshot))
	}

	private func presentCompletedAction(_ snapshot: ActionQueue.Snapshot) {
		guard case .success = snapshot.state,
			  let data = snapshot.result,
			  let stack = try? JSONDecoder().decode(Stack.self, from: data) else { return }

		resetSheets()
		let item = StackDetailsView.NavigationItem(stackID: stack.id.description, stackName: stack.name)
		navigate(to: .stacks, with: item)
	}

	private func switchToTargetServerIfNeeded(for snapshot: ActionQueue.Snapshot) async -> Bool {
		guard let targetServerURL = snapshot.descriptor.targetServerURL,
			  portainerStore.serverURL != targetServerURL else { return true }

		do {
			try await appState.switchPortainerServer(to: targetServerURL).value
			return true
		} catch {
			handleError(error)
			return false
		}
	}
}

private extension SceneDelegate {
	func presentAction(_ snapshot: ActionQueue.Snapshot) {
		switch snapshot.state {
		case .queued, .running:
			presentIndicator(.queuedAction(snapshot: snapshot))
		case .success:
			if actionEditorSheet?.id == snapshot.id {
				actionEditorSheet = nil
			}
			presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
				Task { @MainActor in self?.openCompletedAction(snapshot) }
			})
		case .failure, .interrupted:
			presentActionEditor(snapshot)
			presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
				Task { @MainActor in self?.openActionEditor(snapshot) }
			})
		}
	}
}
