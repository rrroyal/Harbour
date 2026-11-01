//
//  SceneDelegate+ActionQueue.swift
//  Harbour
//

import Foundation
import Navigation
import PortainerKit
#if os(macOS)
import AppKit
#endif

// MARK: - Snapshot Handling

extension SceneDelegate {
	func onActionQueueSnapshotsChange(
		from previousSnapshots: [ActionQueue.Snapshot],
		to snapshots: [ActionQueue.Snapshot]
	) {
		guard isConfigured else { return }
		let previousByID = Dictionary(uniqueKeysWithValues: previousSnapshots.map { ($0.id, $0) })
		for snapshot in snapshots where snapshot.hasChanged(from: previousByID[snapshot.id]) {
			presentAction(snapshot)
		}
	}

	func presentActionEditor(for snapshot: ActionQueue.Snapshot) {
		guard isConfigured else { return }

		guard let action = snapshot.descriptor.action else {
			handleError(ActionRoutingError.missingRecoveryData)
			return
		}

		Task {
			guard await switchToTargetServerIfNeeded(for: snapshot) else { return }

			let failure: ActionQueue.Failure? = switch snapshot.state {
			case .failure(let failure), .interrupted(let failure): failure
			case .queued, .running, .success: nil
			}
			lastActionEditorID = snapshot.id
			let sheet = QueuedActionSheet(id: snapshot.id, action: action, failure: failure)
			queuedActionSheet = sheet
		}
	}

	func presentCompletedAction(for snapshot: ActionQueue.Snapshot) {
		guard isConfigured else { return }

		guard case .success = snapshot.state, let output = snapshot.output else {
			handleError(ActionRoutingError.missingResult)
			return
		}

		Task {
			guard await switchToTargetServerIfNeeded(for: snapshot) else { return }

			switch output {
			case .stack(let stack):
				#if os(macOS)
				if let url = Deeplink.StackDetailsDestination(
					stackID: stack.id.description,
					stackName: stack.name
				).url {
					NSWorkspace.shared.open(url)
				}
				#else
				resetSheets()
				let item = StackDetailsView.NavigationItem(stackID: stack.id.description, stackName: stack.name)
				navigate(to: item)
				#endif
			case .containerOperation, .stackOperation:
				break
			}
		}
	}
}

extension SceneDelegate {
	func onActionEditorDismissed() {
		guard let lastActionEditorID,
			  let snapshot = appState.actionSnapshot(id: lastActionEditorID),
			  snapshot.state.isActive else { return }
		presentIndicator(.queuedAction(snapshot: snapshot))
	}
}

private extension SceneDelegate {
	func switchToTargetServerIfNeeded(for snapshot: ActionQueue.Snapshot) async -> Bool {
		guard let targetServerURL = snapshot.descriptor.targetServerURL,
			  portainerStore.serverURL != targetServerURL else { return true }

		let previousServerURL = portainerStore.serverURL
		do {
			try await appState.switchPortainerServer(to: targetServerURL).value
			return true
		} catch {
			if let previousServerURL, previousServerURL != targetServerURL {
				try? await appState.switchPortainerServer(to: previousServerURL).value
			}
			handleError(error)
			return false
		}
	}
}

extension SceneDelegate {
	enum ActionRoutingError: LocalizedError {
		case missingRecoveryData
		case missingResult
		case actionUnavailable

		var errorDescription: String? {
			switch self {
			case .missingRecoveryData: String(localized: "ActionQueue.Error.MissingRecoveryData")
			case .missingResult: String(localized: "ActionQueue.Error.MissingResult")
			case .actionUnavailable: String(localized: "ActionQueue.Error.ActionUnavailable")
			}
		}
	}
}

private extension SceneDelegate {
	func presentAction(_ snapshot: ActionQueue.Snapshot) {
		let hasEditor = snapshot.descriptor.failureRoute == .editor
		switch snapshot.state {
		case .queued, .running:
			// Actions with an editor present their progress there
			if !hasEditor {
				presentIndicator(.queuedAction(snapshot: snapshot))
			}
		case .success:
			if queuedActionSheet?.id == snapshot.id {
				queuedActionSheet = nil
			}
			if let output = snapshot.output {
				onQueuedOperationCompleted(output)
			}
			if snapshot.descriptor.successRoute == .none {
				presentIndicator(.queuedAction(snapshot: snapshot))
			} else {
				presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
					Task { @MainActor in self?.presentCompletedAction(for: snapshot) }
				})
			}
		case .failure where !hasEditor, .interrupted where !hasEditor:
			presentIndicator(.queuedAction(snapshot: snapshot))
		case .failure:
			presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
				Task { @MainActor in self?.presentActionEditor(for: snapshot) }
			})
		case .interrupted:
			// Cancelled on purpose - don't push the editor in front of the user
			presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
				Task { @MainActor in self?.presentActionEditor(for: snapshot) }
			})
		}
	}
}
