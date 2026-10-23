//
//  PortainerStore+Preview.swift
//  Harbour
//
//  Created by royal on 10/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

// MARK: - PortainerStore+preview

extension PortainerStore {
	/// Creates a store filled with mocked content, for use in previews.
	static func preview(
		endpoints: [Endpoint] = [
			.init(id: 0, name: "Endpoint")
		],
		containers: [Container] = [
			.preview(id: "1", name: "Container1"),
			.preview(id: "2", name: "Container2")
		],
		stacks: [Stack] = [
			.preview(name: "Stack1"),
			.preview(name: "Stack2", status: .inactive)
		],
		preferences: Preferences = Preferences()
	) -> PortainerStore {
		let portainerStore = PortainerStore(preferences: preferences)
		portainerStore.isSetup = true
		portainerStore.endpoints = endpoints
		portainerStore.selectedEndpoint = endpoints.first
		portainerStore.tasksController.endpoints?.cancel()
		portainerStore.tasksController.containers?.cancel()
		portainerStore.tasksController.stacks?.cancel()
		portainerStore.containers = containers
		portainerStore.stacks = stacks
		return portainerStore
	}
}

// MARK: - PortainerStorePreviewModifier

struct PortainerStorePreviewModifier: PreviewModifier {
	typealias Context = PortainerStore

	static func makeSharedContext() async throws -> Context {
		.preview()
	}

	func body(content: Content, context: Context) -> some View {
		content
			.environment(context)
	}
}
