//
//  ContentView+ViewForIOS.swift
//  Harbour
//
//  Created by royal on 26/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

// MARK: - ContentView+ViewForIOS

extension ContentView {
	struct ViewForIOS: View {
		@Environment(SceneDelegate.self) private var sceneDelegate
		@Environment(PortainerStore.self) private var portainerStore
		@Environment(AppState.self) private var appState
		@Environment(\.horizontalSizeClass) private var horizontalSizeClass
		@EnvironmentObject private var preferences: Preferences

		private var columnVisibilityBinding: Binding<NavigationSplitViewVisibility> {
			.init {
				sceneDelegate.isSidebarVisible ? .all : .detailOnly
			} set: {
				sceneDelegate.isSidebarVisible = $0 == .all
			}
		}

		var body: some View {
			@Bindable var sceneDelegate = sceneDelegate

			TabView(selection: $sceneDelegate.activeTab) {
				Tab(value: .containers) {
					/*
					NavigationSplitView(columnVisibility: columnVisibilityBinding) {
						ContainersView(portainerStore: portainerStore, preferences: preferences)
							.navigationDestination(for: ContainerDetailsView.NavigationItem.self) { navigationItem in
								ContainerDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
							}
							.toolbar(removing: .sidebarToggle)
					} detail: {
						NavigationStack(path: $sceneDelegate.navigationState.containersNavigationPath) {
							if let selectedItem = sceneDelegate.navigationState.containerNavigationItem {
								ContainerDetailsView(navigationItem: selectedItem, portainerStore: portainerStore)
							} else {
								Text("ContainersView.NoContainerSelectedPlaceholder")
									.foregroundStyle(.tertiary)
									.navigationDestination(for: ContainerDetailsView.NavigationItem.self) { navigationItem in
										ContainerDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
									}
							}
						}
						.toolbar {
							if !sceneDelegate.isSidebarVisible {
								ToolbarItem(placement: .navigation) {
									SidebarToggleButton()
								}
							}
						}
					}
					 */
					NavigationStack(path: $sceneDelegate.navigationState.containersNavigationPath) {
						ContainersView(portainerStore: portainerStore, preferences: preferences)
							.navigationDestination(for: ContainerDetailsView.NavigationItem.self) { navigationItem in
								ContainerDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
							}
					}
				} label: {
					Label {
						Text(ViewTab.containers.title)
					} icon: {
						ViewTab.containers.icon
					}
				}

				Tab(value: .stacks) {
					/*
					NavigationSplitView(columnVisibility: columnVisibilityBinding) {
						StacksView(portainerStore: portainerStore, preferences: preferences)
							.navigationDestination(for: StackDetailsView.NavigationItem.self) { navigationItem in
								StackDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
							}
							.toolbar(removing: .sidebarToggle)
					} detail: {
						NavigationStack(path: $sceneDelegate.navigationState.stacksNavigationPath) {
							if let selectedItem = sceneDelegate.navigationState.stackNavigationItem {
								StackDetailsView(navigationItem: selectedItem, portainerStore: portainerStore)
							} else {
								Text("StacksView.NoStackSelectedPlaceholder")
									.foregroundStyle(.tertiary)
									.navigationDestination(for: StackDetailsView.NavigationItem.self) { navigationItem in
										StackDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
									}
							}
						}
						.toolbar {
							if !sceneDelegate.isSidebarVisible {
								ToolbarItem(placement: .topBarLeading) {
									SidebarToggleButton()
								}
							}
						}
					}
					 */
					NavigationStack(path: $sceneDelegate.navigationState.stacksNavigationPath) {
						StacksView(portainerStore: portainerStore, preferences: preferences)
							.navigationDestination(for: StackDetailsView.NavigationItem.self) { navigationItem in
								StackDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
							}
					}
				} label: {
					Label {
						Text(ViewTab.stacks.title)
					} icon: {
						ViewTab.stacks.icon
					}
				}
			}
			.sheet(isPresented: $sceneDelegate.isSettingsSheetPresented) {
				SettingsView(portainerStore: portainerStore, appState: appState)
//					.navigationTransition(.zoom(sourceID: SettingsView.id, in: namespace))
			}
		}
	}
}

// MARK: - Previews

#Preview("Empty") {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ContentView.ViewForIOS()
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
		.environment(SceneDelegate())
}

#Preview("Mocked", traits: .modifier(PortainerStorePreviewModifier())) {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ContentView.ViewForIOS()
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
		.environment(SceneDelegate())
}
