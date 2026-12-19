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
		@EnvironmentObject private var store: PortainerStore
		let containers: [Container]

		var body: some View {
			List {
				if store.selectedEndpoint != nil, !store.containers.isEmpty {
					Section {
						OverviewHeader(resultCount: containers.count)
							.listRowInsets(EdgeInsets())
							.listRowBackground(Color.clear)
							.listRowSeparator(.hidden)
					}
				}

				ForEach(containers) { container in
					ContainersView.ContainerNavigationCell(container: container) {
						ContainerCell(container: container)
							.equatable()
							.geometryGroup()
					}
				}
			}
			#if os(iOS)
			.listStyle(.insetGrouped)
			.listSectionSpacing(8)
			#elseif os(macOS)
			.listStyle(.inset)
			#endif
			.animation(.default, value: containers)
		}
	}
}

// MARK: - Previews

#Preview {
	ScrollView {
		ContainersView.ListView(containers: [.preview()])
			.padding()
	}
	.background(Color.groupedBackground)
	.environment(SceneDelegate())
	.withEnvironment()
}
