//
//  ContainerChangeTests.swift
//  HarbourTests
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
@testable import Harbour
import PortainerKit
import Testing

// MARK: - ContainerChangeTests

@Suite("ContainerChange")
struct ContainerChangeTests {
	@Test("Detects created, changed, recreated and removed containers")
	func detectsChanges() throws {
		let old: [Container] = [
			.preview(id: "1", name: "changed", state: .running),
			.preview(id: "2", name: "recreated", state: .running),
			.preview(id: "3", name: "removed", state: .running),
			.preview(id: "4", name: "unchanged", state: .running)
		]
		let new: [Container] = [
			.preview(id: "1", name: "changed", state: .exited),
			.preview(id: "2b", name: "recreated", state: .running),
			.preview(id: "4", name: "unchanged", state: .running),
			.preview(id: "5", name: "created", state: .created)
		]

		let changes = BackgroundHelper.containerChanges(from: old, to: new, endpointID: 7)
		let types = Dictionary(uniqueKeysWithValues: changes.map { ($0.containerName, $0.changeType) })

		#expect(types == [
			"changed": .changed,
			"recreated": .recreated,
			"removed": .removed,
			"created": .created
		])
		#expect(changes.map(\.containerName) == ["changed", "created", "recreated", "removed"])
		#expect(changes.allSatisfy { $0.endpointID == 7 })

		let changed = try #require(changes.first { $0.changeType == .changed })
		#expect(changed.old?.state == .running)
		#expect(changed.new?.state == .exited)
	}

	@Test("Finds no changes for identical lists")
	func noChanges() {
		let containers: [Container] = [.preview(id: "1", name: "a"), .preview(id: "2", name: "b")]
		#expect(BackgroundHelper.containerChanges(from: containers, to: containers, endpointID: 1).isEmpty)
	}

	@Test("Picks the notification title for the number of changes")
	func notificationTitles() throws {
		func changes(_ count: Int) -> [ContainerChange] {
			let containers = (1...count).map { Container.preview(id: "\($0)", name: "c\($0)") }
			return BackgroundHelper.containerChanges(from: [], to: containers, endpointID: 1)
		}

		let single = try #require(changes(1).first)
		let singleTitle = try #require(NotificationHelper.notificationContent(for: [single])?.title)
		#expect(singleTitle == "\(single.changeEmoji) " + String(localized: "Notification.ContainersChanged.Single.Created.Title Name:\("c1")"))

		let three = changes(3)
		let namesJoined = three.map { String(localized: "Notification.ContainersChanged.QuotedName Name:\($0.containerName)") }.formatted(.list(type: .and))
		let threeTitle = try #require(NotificationHelper.notificationContent(for: three)?.title)
		#expect(threeTitle == "📫 " + String(localized: "Notification.ContainersChanged.MultipleReadable.Title Names:\(namesJoined)"))

		let fiveTitle = try #require(NotificationHelper.notificationContent(for: changes(5))?.title)
		#expect(fiveTitle == "📫 " + String(localized: "Notification.ContainersChanged.MultipleUnreadable.Title ChangeCount:\(5)"))
	}

	@Test("Offers only Start for created containers")
	func createdContainerActions() {
		#expect(ContainerAction.actionsForState(.created) == [.start])
	}
}
