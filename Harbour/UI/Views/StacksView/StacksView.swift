//
//  StacksView.swift
//  Harbour
//
//  Created by royal on 31/01/2023.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import CoreSpotlight
import PortainerKit
import SwiftUI

// MARK: - StacksView

struct StacksView: View {
	@Environment(PortainerStore.self) private var portainerStore
	@EnvironmentObject private var preferences: Preferences
	@Environment(AppState.self) private var appState
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Environment(\.errorHandler) private var errorHandler
	@Environment(\.presentIndicator) private var presentIndicator

	@State private var viewModel: ViewModel

	@FocusState private var isFocused: Bool
	@Namespace private var namespace

	init(portainerStore: PortainerStore, preferences: Preferences) {
		_viewModel = State(initialValue: ViewModel(portainerStore: portainerStore, preferences: preferences))
	}

	var body: some View {
		@Bindable var sceneDelegate = sceneDelegate
		let stacks = viewModel.stacks

		StacksList(
			stacks: viewModel.stacks,
			filterByStackNameAction: filterByStackName,
			setStackStateAction: setStackState
		)
		.scrollContentBackground(.hidden)
		.scrollPosition(id: $viewModel.scrollPosition)
		.background {
			if stacks.isEmpty {
				backgroundPlaceholder
			}
		}
		#if os(iOS)
		.background(.groupedBackground, ignoresSafeAreaEdges: .all)
		#elseif os(macOS)
		.background(.clear, ignoresSafeAreaEdges: .all)
		#endif
		.searchable(text: $viewModel.searchText, isPresented: $viewModel.isSearchActive)
		.refreshable(binding: $viewModel.scrollViewIsRefreshing) {
			await fetch().value
		}
		.toolbar {
			toolbarContent
		}
		.focusable()
		.focused($isFocused)
		.focusEffectDisabled()
		.navigationTitle("StacksView.Title")
		.environment(viewModel)
		.animation(.default, value: viewModel.viewState)
//		.animation(.default, value: viewModel.stacks)
		.animation(.default, value: viewModel.isStatusProgressViewVisible)
		.animation(.default, value: appState.actionQueueToolbarSnapshot)
		.sheet(item: $sceneDelegate.stackSheet) {
			onSheetDismiss()
		} content: { sheet in
			switch sheet {
			case .editStack(let stack):
				SheetContentView(stack: stack)
			case .manual:
				SheetContentView(stack: nil)
					#if os(iOS)
					.navigationTransition(.zoom(sourceID: CreateStackManualView.id, in: namespace))
					#endif
			case .creator:
				CreatorSheetContentView()
					#if os(iOS)
					.navigationTransition(.zoom(sourceID: CreateStackManualView.id, in: namespace))
					#endif
			}
		}
		.onChange(of: sceneDelegate.selectedStackNameForStacksView) { _, stackName in
			viewModel.searchText = stackName ?? ""
		}
		.onKeyPress(action: onKeyPress)
		.onContinueUserActivity(CSQueryContinuationActionType) { userActivity in
//			guard sceneDelegate.activeTab == .stacks else { return }
			viewModel.handleSpotlightSearchContinuation(userActivity)
		}
		.task {
			if portainerStore.tasksController.stacks?.isCancelled ?? true {
				await fetch().value
			}
		}
	}
}

// MARK: - Actions

private extension StacksView {
	@discardableResult
	func fetch() -> Task<Void, Never> {
		Task {
			guard portainerStore.isSetup else { return }

			do {
				try await viewModel.fetch().value
			} catch {
				errorHandler(error)
			}
		}
	}

	func filterByStackName(_ stackName: String?) {
		sceneDelegate.navigate(to: .containers)
		sceneDelegate.selectedStackNameForContainersView = stackName
	}

	func setStackState(_ stack: Stack, started: Bool) {
		Task {
			do {
				presentIndicator(.stackStartOrStop(stackName: stack.name, started: started, state: .loading))
				try await viewModel.setStackState(stack, started: started)
				presentIndicator(.stackStartOrStop(stackName: stack.name, started: started, state: .success))
			} catch {
				presentIndicator(.stackStartOrStop(stackName: stack.name, started: started, state: .failure(error)))
				errorHandler(error, showIndicator: false)
			}
		}
	}

	func onKeyPress(_ keyPress: KeyPress) -> KeyPress.Result {
		switch keyPress.key {
			// ⌘F
		case "f" where keyPress.modifiers.contains(.command):
			viewModel.isSearchActive = true
			return .handled
		case "n" where keyPress.modifiers.contains(.command):
			sceneDelegate.stackSheet = .manual
			return .handled
		default:
			return .ignored
		}
	}

	func onSheetDismiss() {
		sceneDelegate.stackSheet = nil
	}
}

// MARK: - Subviews

private extension StacksView {
	@ContentBuilder
	var toolbarContent: some ToolbarContent {
		ActionQueueToolbarItem()

		var createStackToolbarItemPlacement: ToolbarItemPlacement {
			#if os(iOS)
			.navigation
			#elseif os(macOS)
			.primaryAction
			#endif
		}
		ToolbarItem(placement: createStackToolbarItemPlacement) {
			Menu {
				Section {
					Button {
						sceneDelegate.stackSheet = .creator
					} label: {
						Label("StacksView.CreateStack.Creator", systemImage: "wand.and.sparkles")
					}

					Button {
						sceneDelegate.stackSheet = .manual
					} label: {
						Label("StacksView.CreateStack.Manual", systemImage: "doc.text")
					}
				} header: {
					Text("StacksView.CreateStack")
				}
			} label: {
				Label("StacksView.CreateStack", systemImage: SFSymbol.plus)
			} primaryAction: {
				// Open the new creator by default
				sceneDelegate.stackSheet = .creator
			}
			.disabled(!portainerStore.isSetup)
		}
		#if os(iOS)
		._matchedTransitionSource(id: CreateStackManualView.id, in: namespace)
		#endif

		ToolbarItem(placement: .automatic) {
			Menu {
				Toggle(isOn: $preferences.svFilterByActiveEndpoint.withHaptics()) {
					Label("StacksView.Menu.ActiveEndpointOnly", systemImage: SFSymbol.endpoint)

					if let selectedEndpoint = portainerStore.selectedEndpoint {
						Text(selectedEndpoint.name ?? selectedEndpoint.id.description)
					}
				}
				.onChange(of: preferences.svFilterByActiveEndpoint) {
					fetch()
				}

				Toggle(isOn: $preferences.svIncludeLimitedStacks.withHaptics()) {
					Label(
						"StacksView.Menu.IncludeLimitedStacks",
						systemImage: "square.stack.3d.up.trianglebadge.exclamationmark"
					)
				}
				.onChange(of: preferences.svIncludeLimitedStacks) {
					fetch()
				}

//				Divider()
//
//				SidebarToggleButton()

				#if os(iOS)
				Divider()

				Button {
//					Haptics.generateIfEnabled(.sheetPresentation)
					sceneDelegate.isSettingsSheetPresented = true
				} label: {
					Label("SettingsView.Title", systemImage: SFSymbol.settings)
				}
				.keyboardShortcut(",", modifiers: .command)
				#endif
			} label: {
				Label("Generic.More", systemImage: SFSymbol._moreToolbar)
					.labelStyle(.iconOnly)
			}
			.labelStyle(.titleAndIcon)
		}
		#if os(iOS)
		._matchedTransitionSource(id: SettingsView.id, in: namespace)
		#endif

		//		ToolbarItem(placement: .status) {
		//			DelayedView(isVisible: viewModel.isStatusProgressViewVisible) {
		//				ProgressView()
		//			}
		//		}
	}

	@ViewBuilder @MainActor
	private var backgroundPlaceholder: some View {
		let isLoading = viewModel.viewState.isLoading ||
		!(portainerStore.tasksController.stacks?.isCancelled ?? true) ||
		!(appState.portainerServerSwitchTask?.isCancelled ?? true)

		if isLoading {
			ProgressView()
		} else if case .failure = viewModel.viewState {
			viewModel.viewState.backgroundView
		} else if !portainerStore.isSetup {
			ContentUnavailableView(
				"Portainer.NotSetup.Title",
				systemImage: SFSymbol.network,
				description: Text("Portainer.NotSetup.Description")
			)
			.symbolVariant(.slash)
		} else if !viewModel.searchText.isEmpty {
			ContentUnavailableView.search(text: viewModel.searchText)
		} else {
			ContentUnavailableView("StacksView.NoStacksPlaceholder", systemImage: SFSymbol.stack)
				.symbolVariant(.slash)
		}
	}
}

// MARK: - Previews

#Preview("StacksView") {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	StacksView(portainerStore: portainerStore, preferences: preferences)
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
		.environment(SceneDelegate())
}
