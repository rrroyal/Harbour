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
/// Both modes share the stack name - switching between them replaces the rest of the sections, keeping their state.
struct CreateStackView: View {
	@Environment(AppState.self) private var appState
	@Environment(\.dismiss) private var dismiss
	@State private var mode: Mode
	@State private var creatorViewModel: CreateStackCreatorView.ViewModel
	@State private var manualViewModel: CreateStackManualView.ViewModel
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
		let creatorViewModel = CreateStackCreatorView.ViewModel(portainerStore: portainerStore)
		let manualViewModel = CreateStackManualView.ViewModel(portainerStore: portainerStore)
		var mode = mode

		switch draft {
		case .creator(let draft)?:
			mode = .creator
			creatorViewModel.restore(from: draft)
			manualViewModel.serverURL = draft.serverURL
			manualViewModel.configure(stackID: draft.stackID, endpointID: draft.endpointID, name: draft.name, environment: draft.environment)
		case .manual(let draft)?:
			mode = .manual
			manualViewModel.restore(from: draft)
			creatorViewModel.serverURL = draft.serverURL
			creatorViewModel.configure(stackID: draft.stackID, endpointID: draft.endpointID, name: draft.name, environment: draft.environment)
		case nil:
			if let existingStack {
				creatorViewModel.configure(existingStack: existingStack)
				manualViewModel.configure(existingStack: existingStack)
			}
		}

		self._mode = .init(initialValue: mode)
		self._creatorViewModel = .init(initialValue: creatorViewModel)
		self._manualViewModel = .init(initialValue: manualViewModel)
		self.actionID = actionID
		self.failure = failure
	}

	var body: some View {
		Form {
			NameSection(
				name: mode == .creator ? $creatorViewModel.stackName : $manualViewModel.stackName,
				isEditable: shouldCreateNewStack
			)

			switch mode {
			case .creator:
				CreateStackCreatorView()
			case .manual:
				CreateStackManualView()
			}
		}
		.formStyle(.grouped)
		.scrollDismissesKeyboard(.interactively)
		.modifier(CreateStackCreatorView.PresentationsViewModifier(
			viewModel: creatorViewModel,
			submitAction: { submitStack(pullImage: $0) },
			editStackFileAction: { switchMode(to: .manual) }
		))
		.modifier(CreateStackManualView.PresentationsViewModifier(viewModel: manualViewModel))
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				CreateButton(
					isSubmitting: isSubmitting,
					canCreateStack: canCreateStack,
					shouldCreateNewStack: shouldCreateNewStack,
					submitAction: submitStack
				)
			}

			ToolbarItem(placement: .automatic) {
				ModeButton(mode: mode) {
					switchMode(to: mode == .creator ? .manual : .creator)
				}
				.disabled(isSubmitting)
			}
		}
		.actionFailureAlert(
			submissionFailedAlertTitle,
			failure: failure,
			retryAction: canCreateStack ? { submitStack() } : nil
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
		.environment(creatorViewModel)
		.environment(manualViewModel)
		.navigationTitle(shouldCreateNewStack ? "CreateStackView.Title.Create" : "CreateStackView.Title.Update")
		#if os(iOS)
		.navigationBarTitleDisplayMode(.inline)
		#endif
		.addingCloseButton(hasChanges: creatorViewModel.hasChanges || manualViewModel.hasChanges)
		.animation(.default, value: isSubmitting)
		.animation(.default, value: mode)
		.task(id: mode) {
			await fetchStackFileIfNeeded()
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
	}
}

// MARK: - CreateStackView+Helpers

private extension CreateStackView {
	var shouldCreateNewStack: Bool {
		creatorViewModel.shouldCreateNewStack
	}

	var stackName: String {
		switch mode {
		case .creator: creatorViewModel.stackName
		case .manual: manualViewModel.stackName
		}
	}

	var canCreateStack: Bool {
		switch mode {
		case .creator: creatorViewModel.canCreateStack
		case .manual: manualViewModel.canCreateStack
		}
	}

	var submissionFailedAlertTitle: LocalizedStringResource {
		if shouldCreateNewStack {
			"CreateStackView.Alert.CreateFailed \(stackName)"
		} else {
			"CreateStackView.Alert.UpdateFailed \(stackName)"
		}
	}
}

// MARK: - CreateStackView+Actions

private extension CreateStackView {
	func switchMode(to newMode: Mode) {
		guard newMode != mode else { return }
		Haptics.generateIfEnabled(.selectionChanged)

		// Keep the name - the rest of the sections are replaced
		switch newMode {
		case .creator: creatorViewModel.stackName = manualViewModel.stackName
		case .manual: manualViewModel.stackName = creatorViewModel.stackName
		}
		mode = newMode
	}

	/// Fetches the stack file of an existing stack for the current mode, if it hasn't been loaded yet.
	func fetchStackFileIfNeeded() async {
		switch mode {
		case .creator:
			if !creatorViewModel.isStackFileLoaded && !creatorViewModel.isFetchingStackFile {
				await creatorViewModel.fetchStackFile()?.value
			}
		case .manual:
			if let stackID = manualViewModel.stackID, manualViewModel.stackFileContent == nil, !manualViewModel.isFetchingStackFile {
				try? await manualViewModel.fetchStackFile(for: stackID).value
			}
		}
	}

	func submitStack(pullImage: Bool? = nil) {
		guard !isSubmitting, canCreateStack else { return }

		let action: QueuedAction.Stack
		do {
			switch mode {
			case .creator:
				let pullImage = pullImage ?? creatorViewModel.pullImage
				guard let draft = try creatorViewModel.actionDraft(pullImage: pullImage) else { return }
				if !creatorViewModel.isFormattingLossConfirmed && creatorViewModel.losesFormatting(saving: draft.stackFileContent) {
					creatorViewModel.formattingLossConfirmationPullImage = pullImage
					return
				}
				action = .creator(draft)
			case .manual:
				guard let draft = manualViewModel.actionDraft(pullImage: pullImage ?? manualViewModel.pullImage) else { return }
				action = .manual(draft)
			}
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
				.modifier(CreateStackCreatorView.TextFieldViewModifier())
				.modifier(CreateStackCreatorView.RequiredValueViewModifier(hasValue: !name.isReallyEmpty))
				.submitLabel(.done)
				.disabled(!isEditable)
				.foregroundStyle(isEditable ? .primary : .secondary)
			} header: {
				Text("CreateStackView.Name")
			} footer: {
				Text("CreateStackView.Name.Footer")
			}
		}
	}
}

// MARK: - CreateStackView+ModeButton

private extension CreateStackView {
	struct ModeButton: View {
		let mode: Mode
		let action: () -> Void

		var body: some View {
			Button(action: action) {
				switch mode {
				case .creator:
					Label("CreateStackCreatorView.EditStackFile", systemImage: "doc.text")
				case .manual:
					Label("StacksView.CreateStack.Creator", systemImage: "wand.and.sparkles")
				}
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
				if isSubmitting {
					ProgressView()
						#if os(macOS)
						.controlSize(.small)
						#endif
				} else {
					Label(
						shouldCreateNewStack ? "Generic.Create" : "Generic.Update",
						systemImage: SFSymbol.checkmark
					)
				}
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
	let portainerStore = PortainerStore(preferences: preferences)

	NavigationStack {
		CreateStackView(portainerStore: portainerStore)
	}
	.withEnvironment(appState: AppState(portainerStore: portainerStore), preferences: preferences, portainerStore: portainerStore)
	.environment(SceneDelegate())
}
