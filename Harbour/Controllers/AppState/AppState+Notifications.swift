//
//  AppState+Notifications.swift
//  Harbour
//
//  Created by royal on 30/03/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

@preconcurrency import UserNotifications

	extension AppState {
	func handleNotification(_ notification: UNNotificationResponse) {
		pendingNotificationResponses.append(notification)
		notificationRevision += 1
	}

	func claimNotification(for sceneID: UUID) -> UNNotificationResponse? {
		guard isActionQueueRestored, activeSceneIDs.contains(sceneID), !pendingNotificationResponses.isEmpty else { return nil }
		return pendingNotificationResponses.removeFirst()
	}
}
