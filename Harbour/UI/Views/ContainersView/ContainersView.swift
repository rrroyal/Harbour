//
//  ContainersView.swift
//  Harbour
//
//  Created by royal on 17/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonFoundation
import CommonHaptics
import CoreSpotlight
import Navigation
import PortainerKit
import SwiftUI

// MARK: - ContainersView

struct ContainersView: View {
	@EnvironmentObject private var preferences: Preferences
	@Environment(AppState.self) private var appState
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Environment(PortainerStore.self) private var portainerStore
	@Environment(\.errorHandler) private var errorHandler
	@State private var viewModel: ViewModel
	@FocusState private var isFocused: Bool
	@Namespace private var namespace

	init(portainerStore: PortainerStore) {
		_viewModel = State(initialValue: ViewModel(portainerStore: portainerStore))
	}

	var body: some View {
		@Bindable var sceneDelegate = sceneDelegate
		let containers = viewModel.containers

		ContainersList(containers: containers)
			.scrollContentBackground(.hidden)
			.background {
				// Animated here rather than on the whole view, which would also animate its first layout, growing it from zero on launch.
				ZStack {
					if containers.isEmpty {
						BackgroundPlaceholder(
							viewState: viewModel.viewState,
							isLoading: portainerStore.tasksController.endpoints != nil ||
								portainerStore.tasksController.containers != nil ||
								appState.portainerServerSwitchTask != nil,
							isSetup: portainerStore.isSetup,
							selectedEndpoint: portainerStore.selectedEndpoint,
							endpointsAreEmpty: portainerStore.endpoints.isEmpty,
							searchText: viewModel.searchText
						)
					}
				}
				.animation(.default, value: viewModel.viewState)
			}
			#if os(iOS)
			.background(.groupedBackground, ignoresSafeAreaEdges: .all)
			#elseif os(macOS)
			.background(.clear, ignoresSafeAreaEdges: .all)
			#endif
			.searchable(
				text: $viewModel.searchText,
				tokens: $viewModel.searchTokens,
				suggestedTokens: .constant(viewModel.suggestedSearchTokens),
				isPresented: $viewModel.isSearchActive,
				placement: .automatic
//				placement: {
//					#if os(iOS)
//					.automatic
//					#elseif os(macOS)
//					.toolbar
//					#endif
//				}()
			) { token in
				Label(token.title, systemImage: token.icon)
			}
			.refreshable(binding: $viewModel.scrollViewIsRefreshing) {
				await fetch()
			}
			.toolbar {
				toolbarContent
			}
			.focusable()
			.focused($isFocused)
			.focusEffectDisabled()
			.animation(.default, value: appState.actionQueueToolbarSnapshot)
//			.animation(.default, value: portainerStore.removedContainerIDs)
			.navigationTitle("ContainersView.Title")
			.onKeyPress(action: onKeyPress)
			.onChange(of: sceneDelegate.selectedStackNameForContainersView) { _, stackName in
				viewModel.filterByStackName(stackName)
			}
//			.onChange(of: viewModel.searchTokens) { _, tokens in
//				sceneDelegate.selectedStackNameForContainersView = tokens
//					.compactMap {
//						if case .stack(let stackName) = $0 {
//							return stackName
//						}
//						return nil
//					}
//					.last
//			}
			.onContinueUserActivity(CSQueryContinuationActionType) { userActivity in
//				guard sceneDelegate.activeTab == .containers else { return }
				viewModel.handleSpotlightSearchContinuation(userActivity)
			}
			.task {
				if portainerStore.tasksController.containers == nil {
					await fetch()
				}
			}
	}
}

// MARK: - Subviews

private extension ContainersView {
	@ContentBuilder
	var toolbarContent: some ToolbarContent {
		ActionQueueToolbarItem()

		_ToolbarOverflowMenu {
				Group {
					if portainerStore.endpoints.isEmpty {
						Label("ContainersView.Menu.Endpoint.NoEndpointsAvailable", systemImage: SFSymbol.endpoint)
							.symbolVariant(.slash)
					} else {
						let selectedEndpointBinding = Binding<Endpoint?>(
							get: { portainerStore.selectedEndpoint },
							set: {
								Haptics.generateIfEnabled(.light)
								portainerStore.setSelectedEndpoint($0)
							}
						)

						Picker(selection: selectedEndpointBinding) {
							ForEach(portainerStore.endpoints) { endpoint in
								Text(endpoint.name ?? endpoint.id.description)
									.tag(endpoint)
							}
						} label: {
							Label("ContainersView.Menu.Endpoint", systemImage: SFSymbol.endpoint)
							if let selectedEndpoint = selectedEndpointBinding.wrappedValue {
								Text(selectedEndpoint.name ?? selectedEndpoint.id.description)
							}
						}
						.pickerStyle(.menu)
					}
				}

				Divider()

				Picker(selection: $preferences.cvUseGrid.withHaptics()) {
					Label("ContainersView.Menu.ContainerLayout.Grid", systemImage: "square.grid.2x2")
						.tag(true)

					Label("ContainersView.Menu.ContainerLayout.List", systemImage: "rectangle.grid.1x2")
						.tag(false)
				} label: {
					Label("ContainersView.Menu.ContainerLayout", systemImage: "rectangle.3.group")
				}
				.pickerStyle(.menu)

				if !(appState.lastContainerChanges?.isEmpty ?? true) {
					Divider()

					Button {
//						Haptics.generateIfEnabled(.sheetPresentation)
						sceneDelegate.isContainerChangesSheetPresented = true
					} label: {
						Label("ContainersView.Menu.ShowLastContainerChanges", systemImage: "arrow.left.arrow.right")
					}
				}

				#if os(iOS)
				Divider()

				Button {
//					Haptics.generateIfEnabled(.sheetPresentation)
					sceneDelegate.isSettingsSheetPresented = true
				} label: {
					Label("SettingsView.Title", systemImage: SFSymbol.settings)
				}
				.keyboardShortcut(",", modifiers: .command)
				.labelStyle(.titleAndIcon)
				#endif
		}
		#if os(iOS)
		._matchedTransitionSource(id: SettingsView.id, in: namespace)
		#endif

		/*
		#if os(iOS)
		if horizontalSizeClass == .regular {
			ToolbarItem(placement: .navigation) {
				Menu {
					endpointPicker
				} label: {
					Label(selectedEndpointTitle, systemImage: SFSymbol.endpoint)
						.symbolVariant(portainerStore.selectedEndpoint != nil ? .fill : portainerStore.endpoints.isEmpty ? .slash : .none)
				}
				.labelStyle(.iconOnly)
				.animation(.default, value: portainerStore.endpoints.isEmpty)
				.animation(.default, value: portainerStore.selectedEndpoint)
			}
		} else if horizontalSizeClass == .compact && viewModel.canUseEndpointsMenu {
			ToolbarTitleMenu {
				endpointPicker
			}
		}
		#endif
		 */
	}

	struct BackgroundPlaceholder: View {
		let viewState: ViewState<[Container], Error>
		let isLoading: Bool
		let isSetup: Bool
		let selectedEndpoint: Endpoint?
		let endpointsAreEmpty: Bool
		let searchText: String

		var body: some View {
			if viewState.isLoading || isLoading {
				ProgressView()
			} else if case .failure = viewState {
				viewState.backgroundView
			} else if !isSetup {
				ContentUnavailableView(
					"Portainer.NotSetup.Title",
					systemImage: SFSymbol.network,
					description: Text("Portainer.NotSetup.Description")
				)
				.symbolVariant(.slash)
			} else if selectedEndpoint == nil {
				if endpointsAreEmpty {
					ContentUnavailableView(
						"ContainersView.NoEndpointsPlaceholder.Title",
						systemImage: SFSymbol.xmark,
						description: Text("ContainersView.NoEndpointsPlaceholder.Description")
					)
				} else {
					let error = PortainerError.noSelectedEndpoint
					let description = error.recoverySuggestion.map(Text.init)
					ContentUnavailableView(error.localizedDescription, systemImage: SFSymbol.error, description: description)
				}
			} else if !searchText.isEmpty {
				ContentUnavailableView.search(text: searchText)
			} else {
				ContentUnavailableView(
					"ContainersView.NoContainersPlaceholder.Title",
					image: SFSymbol.Custom.container,
					description: Text("ContainersView.NoContainersPlaceholder.Description")
				)
					.symbolVariant(.slash)
			}
		}
	}
}

// MARK: - Actions

private extension ContainersView {
	func fetch() async {
		guard portainerStore.isSetup else { return }

		do {
			try await viewModel.fetch()
		} catch {
			errorHandler(error)
		}
	}

	func onKeyPress(_ keyPress: KeyPress) -> KeyPress.Result {
		switch keyPress.key {
		// ⌘F
		case "f" where keyPress.modifiers.contains(.command):
			viewModel.isSearchActive = true
			return .handled
		default:
			return .ignored
		}
	}
}

// MARK: - Supporting Views

private extension ContainersView {
	struct ContainersList: View {
		@EnvironmentObject private var preferences: Preferences
		let containers: [Container]

		var body: some View {
			ZStack {
				if preferences.cvUseGrid {
					// Lets the collection view scroll under the bars, insetting its content by itself.
					GridView(containers: containers)
						.ignoresSafeArea()
				} else {
					ListView(containers: containers)
				}
			}
			.animation(.default, value: preferences.cvUseGrid)
		}
	}
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ContainersView(portainerStore: portainerStore)
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
		.environment(SceneDelegate())
}
