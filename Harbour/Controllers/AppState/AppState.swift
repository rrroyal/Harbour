//
//  AppState.swift
//  Harbour
//
//  Created by royal on 18/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonOSLog
import Foundation
import Observation
import OSLog
import UserNotifications

// MARK: - AppState

/// Main place for all of the app-related state management.
@Observable @MainActor
final class AppState {

	// MARK: Static Properties

	// MARK: Internal Properties

	internal let logger = Logger(.app)
	internal let portainerStore: PortainerStore
	@ObservationIgnored let actionQueue: ActionQueue

	internal var portainerServerSwitchTask: Task<Void, Error>?
	@ObservationIgnored internal var actionQueueObservationTask: Task<Void, Never>?
	@ObservationIgnored internal var spotlightIndexingTask: Task<Void, Never>?
	@ObservationIgnored internal var pendingNotificationResponses: [UNNotificationResponse] = []

	// MARK: Public Properties

	var lastContainerChanges: [ContainerChange]?
	var actionQueueSnapshots: [ActionQueue.Snapshot] = []
	var isActionQueueRestored = false
	var notificationRevision = 0
	@ObservationIgnored var activeSceneIDs: Set<UUID> = []
	/// Scene that most recently became active - the only one presenting editors of failed actions on its own.
	@ObservationIgnored var lastActiveSceneID: UUID?

	// MARK: init

	init(portainerStore: PortainerStore, actionQueue: ActionQueue? = nil) {
		self.portainerStore = portainerStore
		self.actionQueue = actionQueue ?? ActionQueue(executor: ActionQueue.makeDefaultExecutor())
		self.actionQueueObservationTask = Task { [weak self] in
			await self?.observeActionQueue()
		}
	}

	deinit {
		actionQueueObservationTask?.cancel()
	}
}
