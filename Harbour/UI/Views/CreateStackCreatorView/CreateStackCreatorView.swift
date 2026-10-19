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

	/// Called when the user chooses to edit the stack file manually instead (e.g. because it couldn't be parsed).
	var onEditStackFile: (() -> Void)?

	init(
		portainerStore: PortainerStore,
		existingStack: Stack? = nil,
		draft: QueuedAction.Stack.Creator? = nil,
		actionID: ActionQueue.Action.ID? = nil,
		failure: ActionQueue.Failure? = nil,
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
		self.onEditStackFile = onEditStackFile
	}

	var body: some View {
		Form {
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
		.actionFailureAlert(
			submissionFailedAlertTitle,
			failure: failure,
			retryAction: viewModel.canCreateStack ? { submitStack() } : nil
		)
		.alert(
			Text(submissionFailedAlertTitle),
			isPresented: .init(
				get: { viewModel.createStackError != nil },
				set: { if !$0 { viewModel.createStackError = nil } }
			),
			presenting: viewModel.createStackError
		) { _ in
			// System-provided "OK" button
		} message: { error in
			Text(error.localizedDescription)
		}
		.alert(
			isStackFileInvalid ? "CreateStackCreatorView.Alert.ReadStackFileFailed" : "CreateStackCreatorView.Alert.LoadStackFileFailed",
			isPresented: .init(
				get: { viewModel.fetchStackFileError != nil },
				set: { if !$0 { viewModel.fetchStackFileError = nil } }
			),
			presenting: viewModel.fetchStackFileError
		) { _ in
			// Fetching the stack file again won't fix an invalid one
			if !isStackFileInvalid {
				Button("Generic.TryAgain") {
					viewModel.fetchStackFile()
				}
				.keyboardShortcut(.defaultAction)
			}

			if let onEditStackFile {
				Button("CreateStackCreatorView.EditStackFile", action: onEditStackFile)
					.keyboardShortcut(isStackFileInvalid ? .defaultAction : nil)
			}

			Button("Generic.Cancel", role: .cancel) {
				// The stack can't be edited without its stack file
				dismiss()
			}
		} message: { error in
			Text(error.localizedDescription)
		}
		.alert(
			"CreateStackCreatorView.Alert.FormattingLoss.Title",
			isPresented: .init(
				get: { viewModel.formattingLossConfirmationPullImage != nil },
				set: { if !$0 { viewModel.formattingLossConfirmationPullImage = nil } }
			),
			presenting: viewModel.formattingLossConfirmationPullImage
		) { pullImage in
			Button("CreateStackCreatorView.Alert.FormattingLoss.SaveAnyway") {
				viewModel.isFormattingLossConfirmed = true
				submitStack(pullImage: pullImage)
			}

			if let onEditStackFile {
				Button("CreateStackCreatorView.EditStackFile", action: onEditStackFile)
			}

			Button("Generic.Cancel", role: .cancel) { }
		} message: { _ in
			Text("CreateStackCreatorView.Alert.FormattingLoss.Message")
		}
		.environment(viewModel)
		.navigationTitle(viewModel.shouldCreateNewStack ? "CreateStackView.Title.Create" : "CreateStackView.Title.Update")
		.addingCloseButton(hasChanges: viewModel.hasChanges)
		.animation(.default, value: viewModel.isSubmitting)
		.animation(.default, value: viewModel.isFetchingStackFile)
		.animation(.default, value: viewModel.isStackFileLoaded)
		.animation(.default, value: viewModel.stackEnvironment)
		.task {
			if !viewModel.isStackFileLoaded && !viewModel.isFetchingStackFile {
				await viewModel.fetchStackFile()?.value
			}
		}
	}
}

// MARK: - CreateStackCreatorView+Helpers

private extension CreateStackCreatorView {
	/// Whether the stack file was fetched, but couldn't be parsed.
	var isStackFileInvalid: Bool {
		viewModel.fetchStackFileError is ComposeDocument.Error
	}

	var submissionFailedAlertTitle: LocalizedStringResource {
		if viewModel.shouldCreateNewStack {
			"CreateStackView.Alert.CreateFailed \(viewModel.stackName)"
		} else {
			"CreateStackView.Alert.UpdateFailed \(viewModel.stackName)"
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
				if viewModel.isSubmitting {
					ProgressView()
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
			.disabled(viewModel.isSubmitting)
			.animation(.default, value: viewModel.canCreateStack)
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
					text: $viewModel.stackName.replacing(" ", with: "-")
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
					Label("CreateStackCreatorView.ServiceView.Title.Add", systemImage: SFSymbol.plus)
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
					Label("CreateStackView.AddEnvironmentValue", systemImage: SFSymbol.plus)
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
					Label("CreateStackCreatorView.NetworkView.Title.Add", systemImage: SFSymbol.plus)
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
			let pullImage = pullImage ?? viewModel.pullImage
			do {
				guard let actionDraft = try viewModel.actionDraft(pullImage: pullImage) else { return }
				draft = actionDraft
			} catch {
				Haptics.generateIfEnabled(.error)
				viewModel.createStackError = error
				return
			}

			if !viewModel.isFormattingLossConfirmed && viewModel.losesFormatting(saving: draft.stackFileContent) {
				viewModel.formattingLossConfirmationPullImage = pullImage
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
