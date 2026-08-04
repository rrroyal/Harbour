//
//  AppDelegate.swift
//  Harbour
//
//  Created by royal on 30/03/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Foundation
import UserNotifications

@MainActor
final class AppDelegate: NSObject {
	var appState: AppState?
	private var pendingNotificationResponses: [UNNotificationResponse] = []

	func configure(appState: AppState) {
		self.appState = appState
		for response in pendingNotificationResponses {
			appState.handleNotification(response)
		}
		pendingNotificationResponses.removeAll()
	}

	func handleNotificationResponse(_ response: UNNotificationResponse) {
		if let appState {
			appState.handleNotification(response)
		} else {
			pendingNotificationResponses.append(response)
		}
	}
}
