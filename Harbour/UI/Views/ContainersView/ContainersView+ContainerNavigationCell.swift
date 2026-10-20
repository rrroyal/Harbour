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
		@Environment(PortainerStore.self) private var portainerStore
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
			content()
				.contextMenu {
					ContainerContextMenu(
						container: container,
						onContainerAction: {
							portainerStore.refreshContainers(ids: [container.id])
						}
					)
				}
				.tag(navigationItem)
				.tint(Color.primary)
		}
	}
}
