//
//  ContainersView+ContainerNavigationCell.swift
//  Harbour
//
//  Created by royal on 16/10/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
import SwiftUI

extension ContainersView {
	struct ContainerNavigationCell<Content: View>: View {
		@Environment(PortainerStore.self) private var portainerStore
		@Environment(SceneDelegate.self) private var sceneDelegate
		@EnvironmentObject private var preferences: Preferences
		let container: Container
		@ViewBuilder var content: () -> Content

		private var navigationItem: ContainerDetailsView.NavigationItem {
			.init(
				id: container.id,
				displayName: container.displayName,
				endpointID: portainerStore.selectedEndpoint?.id
			)
		}

		var body: some View {
			@Bindable var sceneDelegate = sceneDelegate

			content()
				.contextMenu {
					ContainerContextMenu(container: container)
				}
				.tag(navigationItem)
				.tint(Color.primary)
				.confirmationDialog(
					"ContainersView.RemoveContainerAlert.Title ContainerName:\(sceneDelegate.containerToRemove?.displayName ?? sceneDelegate.containerToRemove?.id ?? "")",
					item: $sceneDelegate.containerToRemove,
					titleVisibility: .visible
				) { container in
					Button("ContainersView.RemoveContainerAlert.Remove", role: .destructive) {
						Haptics.generateIfEnabled(.heavy)
						sceneDelegate.removeContainer(container)
					}
					.tint(.red)

					Button("Generic.Cancel", role: .cancel) { }
				} message: { _ in
					Text(preferences.containerRemoveVolumes ? "ContainersView.RemoveContainerAlert.Message.RemovingVolumes" : "ContainersView.RemoveContainerAlert.Message")
				}
		}
	}
}
