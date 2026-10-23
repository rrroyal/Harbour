//
//  ContainersView.ListView.swift
//  Harbour
//
//  Created by royal on 23/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

// MARK: - ContainersView+ListView

extension ContainersView {
	struct ListView: View {
		@Environment(SceneDelegate.self) private var sceneDelegate
		@Environment(PortainerStore.self) private var portainerStore

		let containers: [Container]

		var body: some View {
			@Bindable var sceneDelegate = sceneDelegate
			List(selection: $sceneDelegate.navigationState.containers.selection) {
				ForEach(containers) { container in
					ContainersView.ContainerNavigationCell(container: container) {
						ContainerCell(
							container: container,
							isBeingRemoved: portainerStore.removedContainerIDs.contains(container.id)
						)
						.equatable()
						.geometryGroup()
					}
					.groupedListRowBackground(isSelected: sceneDelegate.navigationState.containers.selection?.id == container.id)
				}
			}
			#if os(iOS)
			.listStyle(.insetGrouped)
			#elseif os(macOS)
			.listStyle(.inset)
			#endif
			.animation(.default, value: containers)
		}
	}
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ScrollView {
		ContainersView.ListView(containers: [.preview()])
			.padding()
	}
	.background(Color.groupedBackground)
	.environment(SceneDelegate())
	.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
}
