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
		guard let body = snapshot.descriptor.kind.notificationBody(for: snapshot.state) else { return }
		let settings = await UNUserNotificationCenter.current().notificationSettings()
		guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

		let content = UNMutableNotificationContent()
		content.categoryIdentifier = NotificationIdentifier.actionCompleted
		content.threadIdentifier = NotificationIdentifier.actionCompleted
		content.sound = .default
		content.userInfo = [UserInfoKey.actionID: snapshot.id.uuidString]
		// Name of the container or stack
		content.title = snapshot.descriptor.subtitle ?? snapshot.descriptor.title
		content.body = body

		let request = UNNotificationRequest(
			identifier: "\(NotificationIdentifier.actionCompleted).\(snapshot.id.uuidString)",
			content: content,
			trigger: nil
		)
		try? await UNUserNotificationCenter.current().add(request)
	}
}

// MARK: - ActionQueue.Descriptor.Kind+NotificationBody

extension ActionQueue.Descriptor.Kind {
	/// Body of the notification presented below the name of the container or stack, e.g. `Stopped` - `nil` while the action runs.
	func notificationBody(for state: ActionQueue.State) -> String? {
		switch state {
		case .queued, .running:
			nil
		case .success:
			notificationSuccessStatus
		case .failure(let failure), .interrupted(let failure):
			switch self {
			case .createStack, .updateStack:
				String(localized: "Notification.Action.Failure.Editable Status:\(notificationFailureStatus) Reason:\(failure.description)")
			case .containerOperation, .stackOperation:
				String(localized: "Notification.Action.Failure Status:\(notificationFailureStatus) Reason:\(failure.description)")
			}
		}
	}

	private var notificationSuccessStatus: String {
		switch self {
		case .createStack: String(localized: "Notification.Action.Create.Success")
		case .updateStack: String(localized: "Notification.Action.Update.Success")
		case .containerOperation(.execute(.start)), .stackOperation(.start): String(localized: "Notification.Action.Start.Success")
		case .containerOperation(.execute(.stop)), .stackOperation(.stop): String(localized: "Notification.Action.Stop.Success")
		case .containerOperation(.execute(.restart)): String(localized: "Notification.Action.Restart.Success")
		case .containerOperation(.execute(.kill)): String(localized: "Notification.Action.Kill.Success")
		case .containerOperation(.execute(.pause)): String(localized: "Notification.Action.Pause.Success")
		case .containerOperation(.execute(.unpause)): String(localized: "Notification.Action.Unpause.Success")
		case .containerOperation(.remove), .stackOperation(.remove): String(localized: "Notification.Action.Remove.Success")
		}
	}

	private var notificationFailureStatus: String {
		switch self {
		case .createStack: String(localized: "Notification.Action.Create.Failure")
		case .updateStack: String(localized: "Notification.Action.Update.Failure")
		case .containerOperation(.execute(.start)), .stackOperation(.start): String(localized: "Notification.Action.Start.Failure")
		case .containerOperation(.execute(.stop)), .stackOperation(.stop): String(localized: "Notification.Action.Stop.Failure")
		case .containerOperation(.execute(.restart)): String(localized: "Notification.Action.Restart.Failure")
		case .containerOperation(.execute(.kill)): String(localized: "Notification.Action.Kill.Failure")
		case .containerOperation(.execute(.pause)): String(localized: "Notification.Action.Pause.Failure")
		case .containerOperation(.execute(.unpause)): String(localized: "Notification.Action.Unpause.Failure")
		case .containerOperation(.remove), .stackOperation(.remove): String(localized: "Notification.Action.Remove.Failure")
		}
	}
}
