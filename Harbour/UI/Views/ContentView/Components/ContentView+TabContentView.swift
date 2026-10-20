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
	/// Content of a single tab: a list of items, and details of the selected one.
	///
	/// Regular widths show the list and the details side by side, in a `NavigationSplitView`.
	/// Compact widths push the details onto a `NavigationStack` instead: collapsed into a single column,
	/// `NavigationSplitView` only follows the selection of a `List` in its sidebar, and mishandles popping
	/// a `NavigationStack` nested in its detail column.
	struct TabContentView<Destination: Navigable, Sidebar: View, Detail: View>: View {
		typealias Item = Destination.NavigationItem

		#if os(iOS)
		@Environment(\.horizontalSizeClass) private var horizontalSizeClass
		#endif
		let tab: ViewTab
		@Binding var navigationState: SceneDelegate.TabNavigationState<Destination>
		@ViewBuilder let sidebar: () -> Sidebar
		@ViewBuilder let detail: (Item) -> Detail

		var body: some View {
			Group {
				#if os(iOS)
				if horizontalSizeClass == .compact {
					compactLayout
				} else {
					regularLayout
				}
				#else
				regularLayout
				#endif
			}
			#if os(iOS)
			// The bars show the plain system background when they turn opaque, which clashes with
			// the grouped background the content uses. Give them the same colour so they blend
			// whether or not this tab's list has settled yet.
			.toolbarBackground(.groupedBackground, for: .tabBar, .navigationBar)
			#endif
		}

		private var compactLayout: some View {
			NavigationStack(path: $navigationState.compactPath) {
				sidebarContent
					.navigationDestination(for: Item.self) { item in
						detailContent(for: item)
					}
			}
		}

		private var regularLayout: some View {
			NavigationSplitView {
				sidebarContent
					.environment(\.isInSidebar, true)
			} detail: {
				NavigationStack(path: $navigationState.subdestinations) {
					if let selection = navigationState.selection {
						detailContent(for: selection)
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
		}

		private var sidebarContent: some View {
			sidebar()
				#if os(iOS)
				.toolbarTitleDisplayMode(.large)
				#endif
		}

		private func detailContent(for item: Item) -> some View {
			detail(item)
				.onAppear {
					navigationState.pushPendingSubdestinations()
				}
				.onChange(of: navigationState.pendingSubdestinations) {
					navigationState.pushPendingSubdestinations()
				}
		}
	}
}

// MARK: - Previews

#Preview {
	@Previewable @State var navigationState = SceneDelegate.TabNavigationState<ContainerDetailsView>()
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
