//
//  CreateStackManualView.swift
//  Harbour
//
//  Created by royal on 14/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - CreateStackManualView

struct CreateStackManualView: View {
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Environment(AppState.self) private var appState
	@Environment(\.dismiss) private var dismiss
	@Environment(\.errorHandler) private var errorHandler
	@Environment(\.presentIndicator) private var presentIndicator
		@State private var viewModel: ViewModel
		private let failure: ActionQueue.Failure?
	@FocusState private var focusedField: FocusedField?

	var onEnvironmentEdit: (([KeyValueEntry]) -> Void)?
	var onStackFileSelection: ((String?) -> Void)?
	var onStackCreation: ((Stack) -> Void)?

	init(
		portainerStore: PortainerStore,
		existingStack: Stack? = nil,
		draft: QueuedAction.Stack.Manual? = nil,
		actionID: ActionQueue.Action.ID? = nil,
		failure: ActionQueue.Failure? = nil,
		onEnvironmentEdit: (([KeyValueEntry]) -> Void)? = nil,
		onStackFileSelection: ((String?) -> Void)? = nil,
		onStackCreation: ((Stack) -> Void)? = nil
	) {
		let viewModel = ViewModel(portainerStore: portainerStore)
		if let draft {
			viewModel.stackID = draft.stackID
			viewModel.stackEndpointID = draft.endpointID
			viewModel.stackName = draft.name
				viewModel.stackFileContent = draft.stackFileContent
				viewModel.stackEnvironment = draft.environment
				viewModel.actionID = actionID
				viewModel.pullImage = draft.pullImage
		} else if let existingStack {
			viewModel.stackID = existingStack.id
			viewModel.stackEndpointID = existingStack.endpointID
			viewModel.stackName = existingStack.name
			viewModel.stackEnvironment = existingStack.env?.map { .init(key: $0.name, value: $0.value) } ?? []
		}
		viewModel.resetChanges()
		self._viewModel = .init(initialValue: viewModel)
		self.failure = failure

		self.onEnvironmentEdit = onEnvironmentEdit
		self.onStackFileSelection = onStackFileSelection
		self.onStackCreation = onStackCreation
	}

	private let allowedContentTypes: [UTType] = [
		.yaml,
		.text,
		.plainText
	]

	var body: some View {
		Form {
			NormalizedSection {
				TextField(
					"CreateStackView.Name",
					text: $viewModel.stackName.replacing(" ", with: "-")
				)
				.fontDesign(.monospaced)
				.autocorrectionDisabled()
				.labelsHidden()
				.focused($focusedField, equals: .textfieldName)
				.submitLabel(viewModel.canCreateStack ? .send : .continue)
				.onSubmit {
					submitStack()
				}
				.disabled(!viewModel.shouldCreateNewStack)
				.foregroundStyle(viewModel.shouldCreateNewStack ? .primary : .secondary)
			} header: {
				Text("CreateStackView.Name")
			}

			StackFileSection(
				allowedContentTypes: allowedContentTypes,
				onStackFileSelection: onStackFileSelection
			)
			.onChange(of: viewModel.stackFileContent) { _, newStackFileContent in
				focusedField = nil
				onStackFileSelection?(newStackFileContent)
			}

			StackEnvironmentSection()
				.onChange(of: viewModel.stackEnvironment) { _, newEntries in
					focusedField = nil
					onEnvironmentEdit?(newEntries)
				}
		}
		.formStyle(.grouped)
		.scrollDismissesKeyboard(.interactively)
		.fileImporter(isPresented: $viewModel.isFileImportSheetPresented, allowedContentTypes: allowedContentTypes) { result in
			handleStackFileResult(result)
		}
		.sheet(isPresented: $viewModel.isEnvironmentEntrySheetPresented) {
			viewModel.editedEnvironmentEntry = nil
		} content: {
			let oldEntry = viewModel.editedEnvironmentEntry
			NavigationStack {
				KeyValueEditView(
					entry: oldEntry,
					validateKey: { key in
						viewModel.stackEnvironment.contains { $0 != oldEntry && $0.key == key } ? "KeyValueEditView.Key.Taken" : nil
					}
				) { newEntry in
					viewModel.editEnvironmentEntry(old: oldEntry, new: newEntry)
				} removeAction: {
					if let oldEntry {
						viewModel.editEnvironmentEntry(old: oldEntry, new: nil)
					}
				}
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.navigationTitle(oldEntry != nil ? "CreateStackView.EditEnvironmentValue" : "CreateStackView.AddEnvironmentValue")
				.addingCloseButton()
			}
			.presentationDetents([.medium, .large])
			.presentationSizing(.fitted)
			.presentationDragIndicator(.hidden)
			.presentationContentInteraction(.resizes)
		}
		.sheet(isPresented: $viewModel.isTextEditorSheetPresented) {
			TextEditorView(
				text: Binding(
					get: { viewModel.stackFileContent ?? "" },
					set: { viewModel.stackFileContent = !$0.isReallyEmpty ? $0 : nil }
				),
				navigationTitle: !viewModel.stackName.isEmpty ? viewModel.stackName : String(localized: "Generic.Stack")
			)
		}
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				CreateButton(
					submitAction: submitStack
				)
			}
		}
		.actionFailureAlert(
			viewModel.shouldCreateNewStack
				? "CreateStackView.Alert.CreateFailed \(viewModel.stackName)"
				: "CreateStackView.Alert.UpdateFailed \(viewModel.stackName)",
			failure: failure,
			retryAction: viewModel.canCreateStack ? { submitStack() } : nil
		)
		.environment(viewModel)
		.navigationTitle(viewModel.shouldCreateNewStack ? "CreateStackView.Title.Create" : "CreateStackView.Title.Update")
		.addingCloseButton(hasChanges: viewModel.hasChanges)
		.animation(.default, value: viewModel.isLoading)
		.animation(.default, value: viewModel.isFetchingStackFile)
		.animation(.default, value: viewModel.fetchStackFileError?.localizedDescription)
		.animation(.default, value: viewModel.stackFileContent)
		.animation(.default, value: viewModel.stackEnvironment)
		.animation(.default, value: viewModel.createStackError != nil)
		.task(id: viewModel.stackID) {
				if let stackID = viewModel.stackID, viewModel.actionID == nil {
				do {
					try await viewModel.fetchStackFile(for: stackID).value
				} catch {
					errorHandler(error)
				}
			}
		}
	}
}

// MARK: - CreateStackManualView+CreateButton

extension CreateStackManualView {
	struct CreateButton: View {
		@Environment(ViewModel.self) private var viewModel
		let submitAction: (Bool?) -> Void

		var body: some View {
			Button {
				submitAction(nil)
			} label: {
				if viewModel.isLoading {
					ProgressView()
						#if os(macOS)
						.controlSize(.small)
						#endif
				} else if let error = viewModel.createStackError {
					Text(error.localizedDescription)
				} else {
					Label(
						viewModel.shouldCreateNewStack ? "Generic.Create" : "Generic.Update",
						systemImage: SFSymbol.checkmark
					)
				}
			}
			.keyboardShortcut(.defaultAction)
			.buttonStyle(.borderedProminent)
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

// MARK: - CreateStackManualView+FocusedField

private extension CreateStackManualView {
	enum FocusedField {
		case textfieldName
	}
}

// MARK: - CreateStackManualView+Actions

private extension CreateStackManualView {
	@MainActor
		func submitStack(pullImage: Bool? = nil) {
			guard !viewModel.isSubmitting else { return }
			viewModel.isSubmitting = true
			Task {
				defer { viewModel.isSubmitting = false }
				guard viewModel.canCreateStack else { return }
				Haptics.generateIfEnabled(.buttonPress)
				guard let draft = viewModel.actionDraft(pullImage: pullImage ?? viewModel.pullImage) else { return }
				let action = QueuedAction.stack(.manual(draft))
				if let actionID = viewModel.actionID {
					_ = await appState.retryAction(id: actionID, with: action)
				} else {
					_ = await appState.submitAction(action)
				}
				dismiss()
			}
	}

	func handleStackFileResult(_ result: Result<URL, Error>) {
		do {
			let url = try result.get()
			let stackFileContent = try viewModel.loadStackFile(at: url, securityScopedResource: true)
			Haptics.generateIfEnabled(.selectionChanged)
			onStackFileSelection?(stackFileContent)
		} catch {
			errorHandler(error)
		}
	}
}

// MARK: - Helpers

extension CreateStackManualView {
	static let id: String = "\(Self.self)"
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	NavigationStack {
		CreateStackManualView(portainerStore: portainerStore)
	}
}
