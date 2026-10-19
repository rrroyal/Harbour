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
		guard appState.isActionQueueRestored else { return }
		if !didEstablishActionQueueBaseline {
			didEstablishActionQueueBaseline = true
			presentedActionStates = Dictionary(uniqueKeysWithValues: snapshots.map { ($0.id, $0.state) })
			return
		}
		let previousByID = Dictionary(uniqueKeysWithValues: previousSnapshots.map { ($0.id, $0) })
		for snapshot in snapshots where snapshot.isVisible {
			let previousState = previousByID[snapshot.id]?.state
			guard previousState != snapshot.state else { continue }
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
		guard let recoveryData = snapshot.descriptor.recoveryData else {
			handleError(ActionRoutingError.missingRecoveryData)
			return
		}
		let action: QueuedAction
		do {
			action = try JSONDecoder().decode(QueuedAction.self, from: recoveryData)
		} catch {
			handleError(error)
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
		guard case .success = snapshot.state, let data = snapshot.result else {
			handleError(ActionRoutingError.missingResult)
			return
		}
		let output: QueuedActionOutput
		do {
			output = try JSONDecoder().decode(QueuedActionOutput.self, from: data)
		} catch {
			handleError(error)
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

private extension SceneDelegate {
	enum ActionRoutingError: LocalizedError {
		case missingRecoveryData
		case missingResult

		var errorDescription: String? {
			switch self {
			case .missingRecoveryData: String(localized: "ActionQueue.Error.MissingRecoveryData")
			case .missingResult: String(localized: "ActionQueue.Error.MissingResult")
			}
		}
	}
}

private extension SceneDelegate {
	func presentAction(_ snapshot: ActionQueue.Snapshot) {
		switch snapshot.state {
		case .queued, .running:
//			presentIndicator(.queuedAction(snapshot: snapshot))
			break
		case .success:
			if queuedActionSheet?.id == snapshot.id {
				queuedActionSheet = nil
			}
			presentIndicator(.queuedAction(snapshot: snapshot) { [weak self] in
				Task { @MainActor in self?.openCompletedAction(snapshot) }
			})
		case .failure:
			if snapshot.descriptor.targetServerURL == nil || snapshot.descriptor.targetServerURL == portainerStore.serverURL {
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
