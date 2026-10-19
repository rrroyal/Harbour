//
//  ContentView.swift
//  Harbour
//
//  Created by royal on 15/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonHaptics
import CoreSpotlight
import IndicatorsKit
import Navigation
import SwiftUI

// MARK: - ContentView

struct ContentView: View {
	@Environment(AppState.self) private var appState
	#if os(iOS)
	@Environment(SceneDelegate.self) private var sceneDelegate
	#elseif os(macOS)
	@State private var sceneDelegate = SceneDelegate()
	#endif
	@Environment(PortainerStore.self) private var portainerStore
	@EnvironmentObject private var preferences: Preferences

	var body: some View {
		@Bindable var sceneDelegate = sceneDelegate

		TabView(selection: $sceneDelegate.activeTab) {
			Tab(value: .containers) {
				TabContentView(tab: .containers, navigationState: $sceneDelegate.navigationState.containers) {
					ContainersView(portainerStore: portainerStore)
				} detail: { navigationItem in
					ContainerDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
				}
			} label: {
				Label {
					Text(ViewTab.containers.title)
				} icon: {
					ViewTab.containers.icon
				}
			}

			Tab(value: .stacks) {
				TabContentView(tab: .stacks, navigationState: $sceneDelegate.navigationState.stacks) {
					StacksView(portainerStore: portainerStore, preferences: preferences)
				} detail: { navigationItem in
					StackDetailsView(navigationItem: navigationItem, portainerStore: portainerStore)
				}
			} label: {
				Label {
					Text(ViewTab.stacks.title)
				} icon: {
					ViewTab.stacks.icon
				}
			}
		}
		.tabViewStyle(.tabBarOnly)
		#if os(iOS)
		// Covers the whole window, so the top safe area stays filled even before a freshly
		// created tab's content has settled and applied its own background.
		.background(.groupedBackground, ignoresSafeAreaEdges: .all)
		#endif
		#if os(macOS)
		.tabViewSidebarBottomBar {
			SettingsLink {
				Label("SettingsView.Title", systemImage: SFSymbol.settings)
			}
			.buttonStyle(.customTransparent)
		}
		#endif
		.animation(.default, value: portainerStore.isSetup)
		#if os(iOS)
		.indicatorOverlay(model: sceneDelegate.indicators, alignment: .top, insets: .init(top: 4, leading: 0, bottom: 0, trailing: 0))
		#elseif os(macOS)
		.indicatorOverlay(model: sceneDelegate.indicators, alignment: .topTrailing, insets: .init(top: 8, leading: 0, bottom: 0, trailing: 0))
		#endif
		#if os(iOS)
		.sheet(isPresented: $sceneDelegate.isSettingsSheetPresented) {
			SettingsView(portainerStore: portainerStore, appState: appState)
		}
		#endif
		.sheet(isPresented: $sceneDelegate.isLandingSheetPresented) {
			sceneDelegate.onLandingDismissed()
		} content: {
			LandingView()
				#if os(macOS)
				.sheetMinimumFrame()
				#endif
		}
		.sheet(isPresented: $sceneDelegate.isContainerChangesSheetPresented) {
			NavigationStack {
				ContainerChangeView(changes: appState.lastContainerChanges ?? [])
					.addingCloseButton()
			}
	//		.presentationDetents([.medium, .large])
			#if os(macOS)
			.sheetMinimumFrame()
			#endif
		}
		.sheet(isPresented: $sceneDelegate.isActionQueueSheetPresented) {
			sceneDelegate.onActionQueueSheetDismissed()
		} content: {
			NavigationStack {
				ActionQueueView()
					.addingCloseButton()
			}
			#if os(macOS)
			.sheetMinimumFrame(width: 520, height: 480)
			#endif
		}
		.sheet(item: $sceneDelegate.queuedActionSheet) {
			sceneDelegate.onActionEditorDismissed()
		} content: { sheet in
			NavigationStack {
				Group {
					switch sheet.action {
					case .stack(.manual(let draft)):
						CreateStackManualView(
							portainerStore: portainerStore,
							draft: draft,
							actionID: sheet.id,
							failure: sheet.failure
						)
					case .stack(.creator(let draft)):
						CreateStackCreatorView(
							portainerStore: portainerStore,
							draft: draft,
							actionID: sheet.id,
							failure: sheet.failure
						)
					}
				}
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
			}
		}
		.confirmationDialog(
			"Generic.AreYouSure",
			item: $sceneDelegate.containerToRemove,
			titleVisibility: .visible
		) { container in
			Button("Generic.Remove", role: .destructive) {
				Haptics.generateIfEnabled(.heavy)
				sceneDelegate.removeContainer(container)
			}
			.tint(.red)
		} message: { container in
			Text("ContainersView.RemoveContainerAlert.Message ContainerName:\(container.displayName ?? container.id)")
		}
		.confirmationDialog(
			"Generic.AreYouSure",
			item: $sceneDelegate.stackToRemove,
			titleVisibility: .visible
		) { stack in
			Button("Generic.Remove", role: .destructive) {
				Haptics.generateIfEnabled(.heavy)
				sceneDelegate.removeStack(stack)
			}
			.tint(.red)
		} message: { stack in
			Text("StacksView.RemoveStackAlert.Message StackName:\(stack.name)")
		}
		.onContinueUserActivity(HarbourUserActivityIdentifier.containerDetails) {
			sceneDelegate.onContinueUserActivity($0)
		}
		.onContinueUserActivity(HarbourUserActivityIdentifier.stackDetails) {
			sceneDelegate.onContinueUserActivity($0)
		}
		.onContinueUserActivity(CSSearchableItemActionType) {
			sceneDelegate.onSpotlightUserActivity($0)
		}
		.modifier(SceneEventsModifier(sceneDelegate: sceneDelegate))
		.task(id: ObjectIdentifier(portainerStore)) {
			sceneDelegate.configure(
				portainerStore: portainerStore,
				appState: appState,
				preferences: preferences
			)
		}
		.environment(sceneDelegate)
		.environment(\.errorHandler, .init(target: sceneDelegate))
		.environment(\.presentIndicator, .init(target: sceneDelegate))
		.withNavigation(handler: sceneDelegate)
	}
}

// MARK: - ContentView+SceneEventsModifier

private extension ContentView {
	/// Observes values that only trigger side effects, so that their changes don't invalidate `ContentView`'s body.
	struct SceneEventsModifier: ViewModifier {
		@Environment(AppState.self) private var appState
		@Environment(\.scenePhase) private var scenePhase
		#if os(macOS)
		@Environment(\.openSettings) private var openSettings
		#endif
		let sceneDelegate: SceneDelegate

		func body(content: Content) -> some View {
			content
				.onChange(of: appState.notificationRevision, initial: true) {
					sceneDelegate.handleNextNotificationIfAvailable()
				}
				.onChange(of: appState.actionQueueSnapshots, initial: true) {
					sceneDelegate.onActionQueueSnapshotsChange(from: $0, to: $1)
				}
				.onChange(of: scenePhase, initial: true, sceneDelegate.onScenePhaseChange)
				#if os(macOS)
				// There's no settings sheet on macOS; open the Settings window instead.
				.onChange(of: sceneDelegate.isSettingsSheetPresented) { _, isPresented in
					guard isPresented else { return }
					sceneDelegate.isSettingsSheetPresented = false
					openSettings()
				}
				#endif
		}
	}
}

// MARK: - Previews

#Preview("Empty") {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ContentView()
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
		.environment(SceneDelegate())
}

#Preview("Mocked") {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ContentView()
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
		.environment(SceneDelegate())
}
