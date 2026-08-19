//
//  NotificationHelper+ActionQueue.swift
//  Harbour
//

import Foundation
import UserNotifications

extension NotificationHelper {
	static func requestActionAuthorizationIfNeeded() async {
		let center = UNUserNotificationCenter.current()
		let settings = await center.notificationSettings()
		guard settings.authorizationStatus == .notDetermined else { return }
		_ = try? await center.requestAuthorization(options: [.alert, .sound])
	}

	static func scheduleNotification(for snapshot: ActionQueue.Snapshot) async {
		guard !snapshot.showsSystemProgress else { return }
		let settings = await UNUserNotificationCenter.current().notificationSettings()
		guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

		let content = UNMutableNotificationContent()
		content.categoryIdentifier = NotificationIdentifier.actionCompleted
		content.threadIdentifier = NotificationIdentifier.actionCompleted
		content.sound = .default
		content.userInfo = [UserInfoKey.actionID: snapshot.id.uuidString]
		content.title = snapshot.descriptor.title
		switch snapshot.state {
		case .success:
			content.body = String(localized: "ActionQueue.Notification.Success Body:\(snapshot.descriptor.subtitle ?? snapshot.descriptor.title)")
		case .failure(let failure), .interrupted(let failure):
			content.body = failure.description
		case .queued, .running:
			return
		}

		let request = UNNotificationRequest(
			identifier: "\(NotificationIdentifier.actionCompleted).\(snapshot.id.uuidString)",
			content: content,
			trigger: nil
		)
		try? await UNUserNotificationCenter.current().add(request)
	}
}
