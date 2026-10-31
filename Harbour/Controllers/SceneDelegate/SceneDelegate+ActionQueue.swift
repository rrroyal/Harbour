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

	func openActionEditor(_ snapshot: ActionQueue.Snapshot) {
		guard isConfigured else { return }
		Task { @MainActor in
			guard await switchToTargetServerIfNeeded(for: snapshot) else { return }
			presentActionEditor(snapshot)
		}
	}

	func openCompletedAction(_ snapshot: ActionQueue.Snapshot) {
		guard isConfigured else { return }
		Task { @MainActor in
			guard await switchToTargetServerIfNeeded(for: snapshot) else { return }
			presentCompletedAction(snapshot)
		}
	}

	private func presentActionEditor(_ snapshot: ActionQueue.Snapshot) {
		guard let action = snapshot.descriptor.action else {
			handleError(ActionRoutingError.missingRecoveryData)
			return
		}

		let failure: ActionQueue.Failure? = switch snapshot.state {
		case .failure(let failure), .interrupted(let failure): failure
		case .queued, .running, .success: nil
		}
		lastActionEditorID = snapshot.id
		let sheet = QueuedActionSheet(id: snapshot.id, action: action, failure: failure)
		if isActionQueueSheetPresented {
			pendingQueuedActionSheet = sheet
			isActionQueueSheetPresented = false
		} else {
			queuedActionSheet = sheet
		}
	}

	func onActionQueueSheetDismissed() {
		guard let pendingQueuedActionSheet else { return }
		self.pendingQueuedActionSheet = nil
		queuedActionSheet = pendingQueuedActionSheet
	}

	func onActionEditorDismissed() {
		guard let lastActionEditorID,
			  let snapshot = appState.actionSnapshot(id: lastActionEditorID),
			  snapshot.state.isActive else { return }
		presentIndicator(.queuedAction(snapshot: snapshot))
	}

	private func presentCompletedAction(_ snapshot: ActionQueue.Snapshot) {
		guard case .success = snapshot.state, let output = snapshot.output else {
			handleError(ActionRoutingError.missingResult)
			return
		}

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

	private func switchToTargetServerIfNeeded(for snapshot: ActionQueue.Snapshot) async -> Bool {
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
	/// Whether the editor of a failed action can open on its own - in one scene only, without covering or replacing other sheets.
	var canPresentActionEditorAutomatically: Bool {
		let isPresentingSheet = queuedActionSheet != nil ||
			stackSheet != nil ||
			isSettingsSheetPresented ||
			isContainerChangesSheetPresented ||
			isActionQueueSheetPresented ||
			isLandingSheetPresented
		return scenePhase == .active && appState.lastActiveSceneID == id && !isPresentingSheet
	}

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
					Task { @MainActor in self?.openCompletedAction(snapshot) }
				})
			}
		case .failure where !hasEditor, .interrupted where !hasEditor:
			presentIndicator(.queuedAction(snapshot: snapshot))
		case .failure:
			let isOnTargetServer = snapshot.descriptor.targetServerURL == nil || snapshot.descriptor.targetServerURL == portainerStore.serverURL
			if isOnTargetServer && canPresentActionEditorAutomatically {
				// The editor presents the failure itself - dismiss the progress indicator, if it's visible
				indicators.dismiss(with: PresentedIndicator.queuedAction(snapshot: snapshot).id)
				presentActionEditor(snapshot)
			} else {
				presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
					Task { @MainActor in self?.openActionEditor(snapshot) }
				})
			}
		case .interrupted:
			// Cancelled on purpose - don't push the editor in front of the user
			presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
				Task { @MainActor in self?.openActionEditor(snapshot) }
			})
		}
	}
}
