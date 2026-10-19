//
//  ContainersView+ContainerNavigationCell.swift
//  Harbour
//
//  Created by royal on 16/10/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

extension ContainersView {
	struct ContainerNavigationCell<Content: View>: View {
		@Environment(SceneDelegate.self) private var sceneDelegate
		@Environment(PortainerStore.self) private var portainerStore
		@Environment(\.errorHandler) private var errorHandler
		@Environment(\.presentIndicator) private var presentIndicator
		let container: Container
		/// Whether tapping the cell selects the container itself,
		/// rather than relying on the selection of the enclosing `List`.
		var selectsOnTap = false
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

			Group {
				if selectsOnTap {
					Button {
						sceneDelegate.navigationState.containers.selection = navigationItem
					} label: {
						decoratedContent
					}
					.buttonStyle(.plain)
				} else {
					decoratedContent
				}
			}
			.tag(navigationItem)
			.tint(Color.primary)
		}

		@ViewBuilder
		private var decoratedContent: some View {
			content()
				.contextMenu {
					ContainerContextMenu(
						container: container,
						onContainerAction: {
							portainerStore.refreshContainers(ids: [container.id])
						}
					)
				}
		}
	}
}
