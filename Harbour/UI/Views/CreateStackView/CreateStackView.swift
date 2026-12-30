//
//  CreateStackView.swift
//  Harbour
//
//  Created by royal on 24/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
import SwiftUI

// MARK: - CreateStackView

/// Creates or updates a stack, either with the creator or by editing its stack file manually.
///
/// Both modes edit the same stack - switching between them replaces the mode-specific sections, keeping their state.
struct CreateStackView: View {
	@Environment(AppState.self) private var appState
	@Environment(\.dismiss) private var dismiss
	@State private var viewModel: ViewModel
	@State private var isSubmitting = false
	@State private var submitError: Error?
	private let actionID: ActionQueue.Action.ID?
	private let failure: ActionQueue.Failure?

	init(
		portainerStore: PortainerStore,
		existingStack: Stack? = nil,
		mode: Mode = .creator,
		draft: QueuedAction.Stack? = nil,
		actionID: ActionQueue.Action.ID? = nil,
		failure: ActionQueue.Failure? = nil
	) {
		let viewModel = ViewModel(portainerStore: portainerStore, mode: mode)
		if let draft {
			viewModel.restore(from: draft)
		} else if let existingStack {
			viewModel.configure(existingStack: existingStack)
		}

		self._viewModel = .init(initialValue: viewModel)
		self.actionID = actionID
		self.failure = failure
	}

	var body: some View {
		Form {
			NameSection(
				name: $viewModel.stackName,
				isEditable: viewModel.shouldCreateNewStack
			)

			switch viewModel.mode {
			case .creator:
				CreatorSection()
			case .manual:
				ManualSection()
			}
		}
		.formStyle(.grouped)
		.scrollDismissesKeyboard(.interactively)
		.modifier(CreatorSection.PresentationsViewModifier(
			viewModel: viewModel,
			submitAction: { submitStack(pullImage: $0) },
			editStackFileAction: { viewModel.mode = .manual }
		))
		.modifier(ManualSection.PresentationsViewModifier(viewModel: viewModel))
		.sheet(item: $viewModel.environmentEditorMode) { mode in
			CreatorSection.ServiceView.EditEnvironmentSheetContentView(
				entry: mode.unwrapped,
				environment: $viewModel.stackEnvironment,
				suggestions: .init()
			)
			.modifier(CreatorSection.StyledSheetViewModifier())
		}
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				Menu {
					Picker(selection: $viewModel.mode) {
						Label(CreateStackView.Mode.creator.title, systemImage: CreateStackView.Mode.creator.iconName)
							.tag(CreateStackView.Mode.creator)

						Label(CreateStackView.Mode.manual.title, systemImage: CreateStackView.Mode.manual.iconName)
							.tag(CreateStackView.Mode.manual)
					} label: {
						Label("CreateStackView.CreatorModePicker.Title", systemImage: "wrench.and.screwdriver")
					}
					.pickerStyle(.menu)
				} label: {
					Label("Generic.More", systemImage: SFSymbol.more)
				}
			}

			if #available(anyAppleOS 26.0, *) {
				ToolbarSpacer(.fixed, placement: .primaryAction)
			}

			ToolbarItem(placement: .primaryAction) {
				CreateButton(
					isSubmitting: isSubmitting,
					canCreateStack: viewModel.canCreateStack,
					shouldCreateNewStack: viewModel.shouldCreateNewStack,
					submitAction: submitStack
				)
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
				get: { submitError != nil },
				set: { if !$0 { submitError = nil } }
			),
			presenting: submitError
		) { _ in
			// System-provided "OK" button
		} message: { error in
			Text(error.localizedDescription)
		}
		.environment(viewModel)
		.navigationTitle(viewModel.shouldCreateNewStack ? "CreateStackView.Title.Create" : "CreateStackView.Title.Update")
		#if os(iOS)
		.navigationBarTitleDisplayMode(.inline)
		#endif
		.addingCloseButton(hasChanges: viewModel.hasChanges)
		.animation(.default, value: isSubmitting)
		.animation(.default, value: viewModel.mode)
		.animation(.default, value: viewModel.stackEnvironment)
		.task {
			// Existing stacks need their stack file - both for editing it manually and for the creator
			if !viewModel.shouldCreateNewStack && !viewModel.isFetchingStackFile && (viewModel.stackFileContent == nil || !viewModel.isStackFileLoaded) {
				await viewModel.fetchStackFile()?.value
			}
		}
	}
}

// MARK: - CreateStackView+Mode

extension CreateStackView {
	enum Mode {
		/// Building the stack with the creator.
		case creator
		/// Editing the stack file manually.
		case manual

		var title: LocalizedStringResource {
			switch self {
			case .creator:
				"CreateStackView.CreatorModePicker.Creator"
			case .manual:
				"CreateStackView.CreatorModePicker.Manual"
			}
		}

		var iconName: String {
			switch self {
			case .creator:
				"sparkle.text.clipboard"
			case .manual:
				"long.text.page.and.pencil"
			}
		}
	}
}

// MARK: - CreateStackView+Helpers

private extension CreateStackView {
	var submissionFailedAlertTitle: LocalizedStringResource {
		if viewModel.shouldCreateNewStack {
			"CreateStackView.Alert.CreateFailed \(viewModel.stackName)"
		} else {
			"CreateStackView.Alert.UpdateFailed \(viewModel.stackName)"
		}
	}
}

// MARK: - CreateStackView+Actions

private extension CreateStackView {
	func submitStack(pullImage: Bool? = nil) {
		guard !isSubmitting, viewModel.canCreateStack else { return }

		let pullImage = pullImage ?? viewModel.pullImage
		let action: QueuedAction.Stack
		do {
			guard let draft = try viewModel.actionDraft(pullImage: pullImage) else { return }
			if case .creator(let creatorDraft) = draft,
			   !viewModel.isFormattingLossConfirmed && viewModel.losesFormatting(saving: creatorDraft.stackFileContent) {
				viewModel.formattingLossConfirmationPullImage = pullImage
				return
			}
			action = draft
		} catch {
			Haptics.generateIfEnabled(.error)
			submitError = error
			return
		}

		Haptics.generateIfEnabled(.buttonPress)
		isSubmitting = true
		Task {
			defer { isSubmitting = false }
			do {
				if let actionID {
					try await appState.retryAction(id: actionID, with: .stack(action))
				} else {
					try await appState.submitAction(.stack(action))
				}
				dismiss()
			} catch {
				Haptics.generateIfEnabled(.error)
				submitError = error
			}
		}
	}
}

// MARK: - CreateStackView+NameSection

private extension CreateStackView {
	struct NameSection: View {
		@Binding var name: String
		let isEditable: Bool

		var body: some View {
			NormalizedSection {
				TextField(
					"CreateStackView.Name",
					text: $name.replacing(" ", with: "-")
				)
				.modifier(CreatorSection.TextFieldViewModifier())
				.modifier(CreatorSection.RequiredValueViewModifier(hasValue: !name.isReallyEmpty))
				.submitLabel(.done)
				.disabled(!isEditable)
				.foregroundStyle(isEditable ? .primary : .secondary)
			} header: {
				Text("CreateStackView.Name")
			} footer: {
				Text(isEditable ? "CreateStackView.Name.Footer" : "CreateStackView.Name.Footer.Immutable")
			}
		}
	}
}

// MARK: - CreateStackView+CreateButton

private extension CreateStackView {
	struct CreateButton: View {
		let isSubmitting: Bool
		let canCreateStack: Bool
		let shouldCreateNewStack: Bool
		let submitAction: (_ pullImage: Bool?) -> Void

		var body: some View {
			Button {
				submitAction(nil)
			} label: {
				Group {
					if isSubmitting {
						ProgressView()
							#if os(macOS)
							.controlSize(.small)
							#endif
					} else {
						Label(
							shouldCreateNewStack ? "Generic.Create" : "Generic.Update",
							systemImage: "paperplane"
						)
					}
				}
				.transition(.opacity)
			}
			.buttonStyle(.borderedProminent)
			.keyboardShortcut(.defaultAction)
			.contextMenu {
				if !shouldCreateNewStack {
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
			.disabled(!canCreateStack || isSubmitting)
			.animation(.default, value: canCreateStack)
		}
	}
}

// MARK: - CreateStackView+ID

extension CreateStackView {
	static let id: String = "\(Self.self)"
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview()

	NavigationStack {
		CreateStackView(portainerStore: portainerStore)
	}
	.withEnvironment(appState: AppState(portainerStore: portainerStore), preferences: preferences, portainerStore: portainerStore)
	.environment(SceneDelegate())
}
