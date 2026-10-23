//
//  SceneDelegate.swift
//  Harbour
//
//  Created by royal on 16/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonOSLog
import IndicatorsKit
import OSLog
import PortainerKit
import SwiftUI

// MARK: - SceneDelegate

@Observable @MainActor
final class SceneDelegate: NSObject {

	// MARK: Properties

	let logger = Logger(.scene)
	let indicators = Indicators()
	let id = UUID()

	// swiftlint:disable implicitly_unwrapped_optional
	@ObservationIgnored private(set) var portainerStore: PortainerStore!
	@ObservationIgnored private(set) var appState: AppState!
	@ObservationIgnored private(set) var preferences: Preferences!
	@ObservationIgnored private(set) var isConfigured = false
	// swiftlint:enable implicitly_unwrapped_optional

	// MARK: Navigation

	var scenePhase: ScenePhase?

	var activeTab: ViewTab = .containers

	var navigationState = NavigationState()

	// MARK: Sheets

	var isLandingSheetPresented: Bool = false
	var isSettingsSheetPresented = false
	var stackSheet: StackSheet?
	var isContainerChangesSheetPresented = false
	var isActionQueueSheetPresented = false
	var queuedActionSheet: QueuedActionSheet?
	@ObservationIgnored var pendingQueuedActionSheet: QueuedActionSheet?
	@ObservationIgnored var lastActionEditorID: ActionQueue.Action.ID?

	var containerToRemove: Container?
	var stackToRemove: Stack?
	/// Last container action executed successfully, letting views showing the container refresh.
	var lastExecutedContainerAction: ExecutedContainerAction?

	var selectedStackNameForContainersView: String?
	var selectedStackNameForStacksView: String?
}

extension SceneDelegate {
	struct QueuedActionSheet: Identifiable {
		let id: ActionQueue.Action.ID
		let action: QueuedAction
		let failure: ActionQueue.Failure?
	}
}

// MARK: - SceneDelegate+StackSheet

extension SceneDelegate {
	enum StackSheet: Identifiable {
		case create
		case edit(Stack)

		var id: String {
			switch self {
			case .create:
				"create"
			case .edit(let stack):
				"edit-\(stack.id)"
			}
		}
	}
}

// MARK: - SceneDelegate+Configuration

extension SceneDelegate {
	func configure(portainerStore: PortainerStore, appState: AppState, preferences: Preferences) {
		self.portainerStore = portainerStore
		self.appState = appState
		self.preferences = preferences
		self.isConfigured = true
		self.isLandingSheetPresented = !preferences.landingDisplayed
		if scenePhase == .active {
			appState.sceneDidBecomeActive(id)
			handleNextNotificationIfAvailable()
		}
	}
}

// MARK: - SceneDelegate+Actions

extension SceneDelegate {
	func onLandingDismissed() {
		preferences.landingDisplayed = true
	}
}
