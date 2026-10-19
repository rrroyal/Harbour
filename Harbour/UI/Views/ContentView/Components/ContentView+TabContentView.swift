//
//  ContentView+TabContentView.swift
//  Harbour
//
//  Created by royal on 26/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Navigation
import SwiftUI

// MARK: - ContentView+TabContentView

extension ContentView {
	/// Content of a single tab, laid out as a two-column split view:
	/// a list of items in the sidebar and details of the selected one in the detail column.
	struct TabContentView<Item: NavigableItem, Sidebar: View, Detail: View>: View {
		let tab: ViewTab
		@Binding var navigationState: SceneDelegate.TabNavigationState<Item>
		@ViewBuilder let sidebar: () -> Sidebar
		@ViewBuilder let detail: (Item) -> Detail

		var body: some View {
			NavigationSplitView(preferredCompactColumn: $navigationState.preferredCompactColumn) {
				sidebar()
					#if os(iOS)
					.toolbarTitleDisplayMode(.large)
					#endif
			} detail: {
				NavigationStack(path: $navigationState.path) {
					if let selection = navigationState.selection {
						detail(selection)
							.id(selection)
					} else {
						ContentUnavailableView {
							Label {
								Text(tab.emptySelectionTitle)
							} icon: {
								tab.icon
							}
						}
						#if os(iOS)
						.background(.groupedBackground, ignoresSafeAreaEdges: .all)
						#endif
					}
				}
			}
			#if os(iOS)
			// The bars show the plain system background when they turn opaque, which clashes with
			// the grouped background the content uses. Give them the same colour so they blend
			// whether or not this tab's list has settled yet.
			.toolbarBackground(.groupedBackground, for: .tabBar, .navigationBar)
			#endif
		}
	}
}

// MARK: - Previews

#Preview {
	@Previewable @State var navigationState = SceneDelegate.TabNavigationState<ContainerDetailsView.NavigationItem>()
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)

	ContentView.TabContentView(tab: .containers, navigationState: $navigationState) {
		ContainersView(portainerStore: portainerStore)
	} detail: { navigationItem in
		ContainerDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
	}
	.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
	.environment(SceneDelegate())
}
