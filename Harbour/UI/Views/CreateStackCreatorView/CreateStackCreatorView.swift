//
//  CreateStackCreatorView.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
import SwiftUI

// TODO: (UI) Haptics

struct CreateStackCreatorView: View {
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Environment(AppState.self) private var appState
	@Environment(\.dismiss) private var dismiss
	@Environment(\.presentIndicator) private var presentIndicator
	@State private var viewModel: ViewModel
	private let failure: ActionQueue.Failure?

	var onStackCreation: ((Stack) -> Void)?
	/// Called when the user chooses to edit the stack file manually instead (e.g. because it couldn't be parsed).
	var onEditStackFile: (() -> Void)?

	init(
		portainerStore: PortainerStore,
		existingStack: Stack? = nil,
		draft: QueuedAction.Stack.Creator? = nil,
		actionID: ActionQueue.Action.ID? = nil,
		failure: ActionQueue.Failure? = nil,
		onStackCreation: ((Stack) -> Void)? = nil,
		onEditStackFile: (() -> Void)? = nil
	) {
		let viewModel = ViewModel(portainerStore: portainerStore)
		if let draft {
			viewModel.restore(from: draft, actionID: actionID)
		} else if let existingStack {
			viewModel.configure(existingStack: existingStack)
		}
		self._viewModel = .init(initialValue: viewModel)
		self.failure = failure
		self.onStackCreation = onStackCreation
		self.onEditStackFile = onEditStackFile
	}

	var body: some View {
		Form {
			if let failure {
				ActionErrorSection(failure: failure)
			}
			if let fetchStackFileError = viewModel.fetchStackFileError {
				StackFileErrorSection(error: fetchStackFileError, onEditStackFile: onEditStackFile)
			}
			NameSection()
			if viewModel.isStackFileLoaded {
				ServicesSection()
				EnvironmentSection()
				// TODO: (Docker) Volumes
				NetworksSection()
			}
		}
		.formStyle(.grouped)
		.scrollDismissesKeyboard(.interactively)
		.overlay {
			if viewModel.isFetchingStackFile {
				ProgressView("CreateStackView.FetchingStackFile")
			}
		}
		.sheet(item: $viewModel.serviceEditorMode) { mode in
			NavigationStack {
				ServiceView(service: mode.unwrapped)
					.addingCloseButton()
			}
			.modifier(StyledSheetViewModifier(presentationDetents: [.large]))
			.environment(viewModel)
		}
		.sheet(item: $viewModel.networkEditorMode) { mode in
			ServiceView.EditNetworkSheetContentView(
				network: mode.unwrapped,
				networks: $viewModel.networks,
				onDidSave: nil
			)
			.modifier(StyledSheetViewModifier())
		}
		.sheet(item: $viewModel.environmentEditorMode) { mode in
			ServiceView.EditEnvironmentSheetContentView(
				entry: mode.unwrapped,
				environment: $viewModel.stackEnvironment,
				suggestions: .init()
			)
			.modifier(StyledSheetViewModifier())
		}
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				CreateButton(submitAction: submitStack)
			}
		}
		.environment(viewModel)
		.navigationTitle(viewModel.shouldCreateNewStack ? "CreateStackView.Title.Create" : "CreateStackView.Title.Update")
		.animation(.default, value: viewModel.isLoading)
		.animation(.default, value: viewModel.isFetchingStackFile)
		.animation(.default, value: viewModel.isStackFileLoaded)
		.animation(.default, value: viewModel.fetchStackFileError != nil)
		.animation(.default, value: viewModel.stackEnvironment)
		.animation(.default, value: viewModel.createStackError != nil)
		.task {
			if !viewModel.isStackFileLoaded && !viewModel.isFetchingStackFile {
				await viewModel.fetchStackFile()?.value
			}
		}
	}
}

// MARK: - CreateStackCreatorView+CreateButton

extension CreateStackCreatorView {
	struct CreateButton: View {
		@Environment(CreateStackCreatorView.ViewModel.self) private var viewModel

		let submitAction: (_ pullImage: Bool?) -> Void

		var body: some View {
			Button {
				submitAction(nil)
			} label: {
				if viewModel.isLoading {
					ProgressView()
				} else if let error = viewModel.createStackError {
					Text(error.localizedDescription)
				} else {
					Label(
						viewModel.shouldCreateNewStack ? "Generic.Create" : "Generic.Update",
						systemImage: SFSymbol.checkmark
					)
				}
			}
			.buttonStyle(.borderedProminent)
			.keyboardShortcut(.defaultAction)
			.contextMenu {
				if !viewModel.shouldCreateNewStack {
					Button {
						submitAction(true)
					} label: {
						Label(
							"CreateStackView.Update.PullingImage",
							systemImage: "square.and.arrow.up.on.square"
						)
					}
				}
			}
			.disabled(!viewModel.canCreateStack)
			.disabled(viewModel.isLoading)
			.animation(.default, value: viewModel.canCreateStack)
		}
	}
}

// MARK: - StackFileErrorSection

private extension CreateStackCreatorView {
	struct StackFileErrorSection: View {
		@Environment(CreateStackCreatorView.ViewModel.self) private var viewModel

		let error: Error
		let onEditStackFile: (() -> Void)?

		var body: some View {
			NormalizedSection {
				Label {
					Text(error.localizedDescription)
				} icon: {
					Image(systemName: SFSymbol.error)
						.foregroundStyle(.red)
				}
				.listRowBackground(Color.red.opacity(0.1))

				Button {
					Haptics.generateIfEnabled(.light)
					viewModel.fetchStackFile()
				} label: {
					Label("ActionQueue.Action.Retry", systemImage: SFSymbol.reload)
						.fullWidth(alignment: .leading)
				}
				.disabled(viewModel.isFetchingStackFile)

				if let onEditStackFile {
					Button {
						onEditStackFile()
					} label: {
						Label("CreateStackCreatorView.EditStackFile", systemImage: "doc.text")
							.fullWidth(alignment: .leading)
					}
				}
			} header: {
				Text("CreateStackCreatorView.StackFileErrorSection.Header")
			} footer: {
				Text("CreateStackCreatorView.StackFileErrorSection.Footer")
			}
		}
	}
}

// MARK: - NameSection

private extension CreateStackCreatorView {
	struct NameSection: View {
		@Environment(CreateStackCreatorView.ViewModel.self) private var viewModel
		@FocusState private var isFocused: Bool

		var body: some View {
			@Bindable var viewModel = viewModel

			NormalizedSection {
				TextField(
					"CreateStackView.Name",
					value: $viewModel.stackName.replacing(" ", with: "-"),
					formatter: ReplacingCharactersFormatter(replacing: " ", with: "-")
				)
				.modifier(CreateStackCreatorView.TextFieldViewModifier())
				.modifier(CreateStackCreatorView.RequiredValueViewModifier(hasValue: !viewModel.stackName.isReallyEmpty))
				.submitLabel(.done)
				.focused($isFocused)
				.disabled(!viewModel.shouldCreateNewStack)
				.foregroundStyle(viewModel.shouldCreateNewStack ? .primary : .secondary)
			} header: {
				Text("CreateStackView.Name")
			} footer: {
				Text("CreateStackView.Name.Footer")
			}
		}
	}
}

// MARK: - ServicesSection

private extension CreateStackCreatorView {
	struct ServicesSection: View {
		@Environment(CreateStackCreatorView.ViewModel.self) private var viewModel

		var body: some View {
			NormalizedSection {
				ForEach(viewModel.services) { service in
					Button {
						viewModel.serviceEditorMode = .edit(service)
					} label: {
						Text(service.serviceName)
							.fontDesign(.monospaced)
							.fullWidth(alignment: .leading)
					}
					//					.contextMenu {
					//						Button {
					//							viewModel.serviceEditorMode = .edit(service)
					//						} label: {
					//							Label("Generic.Edit", systemImage: SFSymbol.edit)
					//						}
					//						.labelStyle(.titleAndIcon)
					//
					//						Button(role: .destructive) {
					//							viewModel.removeService(service)
					//						} label: {
					//							Label("Generic.Remove", systemImage: SFSymbol.remove)
					//						}
					//						.labelStyle(.titleAndIcon)
					//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							viewModel.removeService(service)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button {
					viewModel.serviceEditorMode = .add
				} label: {
					Label("Generic.Add", systemImage: SFSymbol.plus)
						.fullWidth(alignment: .leading)
				}
				.modifier(CreateStackCreatorView.RequiredValueViewModifier(hasValue: !viewModel.services.isEmpty))
			} header: {
				Text("CreateStackView.ComposeCreator.Services")
			} footer: {
				Text("CreateStackView.ComposeCreator.Services.Footer")
			}
			.animation(.default, value: viewModel.services)
		}
	}
}

// MARK: - EnvironmentSection

private extension CreateStackCreatorView {
	struct EnvironmentSection: View {
		@Environment(CreateStackCreatorView.ViewModel.self) private var viewModel

		var body: some View {
			let environmentSorted = viewModel.stackEnvironment.sorted()

			NormalizedSection {
				ForEach(environmentSorted) { entry in
					Button {
						viewModel.environmentEditorMode = .edit(entry)
					} label: {
						LabeledContent {
							Text(entry.value)
								.multilineTextAlignment(.trailing)
						} label: {
							Text(entry.key)
						}
						.fullWidth(alignment: .leading)
					}
					.fontDesign(.monospaced)
					//					.contextMenu {
					//						Button(role: .destructive) {
					//							Haptics.generateIfEnabled(.light)
					//							viewModel.editEnvironmentEntry(old: entry, new: nil)
					//						} label: {
					//							Label("Generic.Remove", systemImage: SFSymbol.remove)
					//						}
					//						.labelStyle(.titleAndIcon)
					//						.tint(.red)
					//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							Haptics.generateIfEnabled(.light)
							viewModel.editEnvironmentEntry(old: entry, new: nil)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button {
					viewModel.environmentEditorMode = .add
				} label: {
					Label("Generic.Add", systemImage: SFSymbol.plus)
						.fullWidth(alignment: .leading)
				}
			} header: {
				Text("CreateStackCreatorView.EnvironmentSection.Header")
			} footer: {
				let randomKey = viewModel.stackEnvironment.randomElement()?.key
				let loc: LocalizedStringResource = if let randomKey {
					"CreateStackCreatorView.EnvironmentSection.FooterWithKey \(randomKey)"
				} else {
					"CreateStackCreatorView.EnvironmentSection.Footer"
				}
				Text(loc)
					.contentTransition(.opacity)
					.animation(.default, value: randomKey)
			}
			.animation(.default, value: environmentSorted)
		}
	}
}

// MARK: - NetworksSection

private extension CreateStackCreatorView {
	struct NetworksSection: View {
		@Environment(CreateStackCreatorView.ViewModel.self) private var viewModel

		var body: some View {
			NormalizedSection {
				ForEach(viewModel.networks) { network in
					Button {
						viewModel.networkEditorMode = .edit(network)
					} label: {
						Text(network.name)
							.fontDesign(.monospaced)
							.fullWidth(alignment: .leading)
					}
					//					.contextMenu {
					//						Button {
					//							viewModel.networkEditorMode = .edit(network)
					//						} label: {
					//							Label("Generic.Edit", systemImage: SFSymbol.edit)
					//						}
					//						.labelStyle(.titleAndIcon)
					//
					//						Button(role: .destructive) {
					//							viewModel.removeNetwork(network)
					//						} label: {
					//							Label("Generic.Remove", systemImage: SFSymbol.remove)
					//						}
					//						.labelStyle(.titleAndIcon)
					//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							viewModel.removeNetwork(network)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button {
					viewModel.networkEditorMode = .add
				} label: {
					Label("Generic.Add", systemImage: SFSymbol.plus)
						.fullWidth(alignment: .leading)
				}
			} header: {
				Text("CreateStackView.ComposeCreator.Networks")
			} footer: {
				Text("CreateStackView.ComposeCreator.Networks.Footer")
			}
			.animation(.default, value: viewModel.networks)
		}
	}
}

// MARK: - Actions

private extension CreateStackCreatorView {
	@MainActor
	func submitStack(pullImage: Bool? = nil) {
		guard !viewModel.isSubmitting else { return }
		viewModel.isSubmitting = true
		Task {
			defer { viewModel.isSubmitting = false }
			guard viewModel.canCreateStack else { return }
			Haptics.generateIfEnabled(.light)

			let draft: QueuedAction.Stack.Creator
			do {
				guard let actionDraft = try viewModel.actionDraft(pullImage: pullImage ?? viewModel.pullImage) else { return }
				draft = actionDraft
			} catch {
				Haptics.generateIfEnabled(.error)
				viewModel.handleCreateStackError(error)
				return
			}

			let action = QueuedAction.stack(.creator(draft))
			if let actionID = viewModel.actionID {
				_ = await appState.retryAction(id: actionID, with: action)
			} else {
				_ = await appState.submitAction(action)
			}
			dismiss()
		}
	}
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)

	NavigationStack {
		CreateStackCreatorView(portainerStore: portainerStore)
			.environment(SceneDelegate())
	}
}

