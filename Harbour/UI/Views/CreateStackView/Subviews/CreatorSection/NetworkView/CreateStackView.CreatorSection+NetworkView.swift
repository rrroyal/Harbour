//
//  CreateStackView.CreatorSection+NetworkView.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

extension CreateStackView.CreatorSection {
	struct NetworkView: View {
		@Environment(\.dismiss) private var dismiss
		@Environment(CreateStackView.ViewModel.self) private var viewModel

		var network: CreateStackView.ViewModel.Network?
		var onDidSave: ((CreateStackView.ViewModel.Network) -> Void)?

		@State private var name: String
		@State private var external: Bool
		@State private var isRemoveConfirmationPresented = false
		@State private var isSaved = false
		@FocusState private var focusedField: Field?

		init(
			network: CreateStackView.ViewModel.Network?,
			onDidSave: ((CreateStackView.ViewModel.Network) -> Void)? = nil
		) {
			self.network = network
			self.onDidSave = onDidSave
			self._name = .init(initialValue: network?.name ?? "")
			self._external = .init(initialValue: network?.external ?? false)
		}

		var body: some View {
			Form {
				NameSection(
					name: $name,
					isNameTaken: isNameTaken,
					focusedField: $focusedField,
					onSubmit: saveNetwork
				)

				ExternalToggleSection(
					external: $external
				)
			}
			.formStyle(.grouped)
			.scrollDisabled(true)
			.scrollDismissesKeyboard(.interactively)
			.navigationTitle(network != nil ? "CreateStackView.CreatorSection.NetworkView.Title.Edit" : "CreateStackView.CreatorSection.NetworkView.Title.Add")
			#if os(iOS)
			.navigationBarTitleDisplayMode(.inline)
			#endif
			.toolbar {
				ToolbarItem(placement: .confirmationAction) {
					Button {
						saveNetwork()
					} label: {
						Label(
							network != nil ? "Generic.Save" : "Generic.Add",
							systemImage: network != nil ? SFSymbol.apply : SFSymbol.plus
						)
					}
					.buttonStyle(.borderedProminent)
					.keyboardShortcut(.defaultAction)
					.disabled(!canSave)
				}

				if let network {
					ToolbarItem(placement: .destructiveAction) {
						Button(role: .destructive) {
							Haptics.generateIfEnabled(.warning)
							isRemoveConfirmationPresented = true
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
						.buttonStyle(.borderedProminent)
						.tint(.red)
						.removalConfirmation(
							Text("CreateStackView.CreatorSection.RemoveNetworkAlert.Title NetworkName:\(network.name)"),
							isPresented: $isRemoveConfirmationPresented,
							removeLabel: Text("CreateStackView.CreatorSection.RemoveNetworkAlert.Remove"),
							message: viewModel.isNetworkUsed(network) ? Text("CreateStackView.CreatorSection.RemoveNetworkAlert.Message") : nil
						) {
							viewModel.removeNetwork(network)
							dismiss()
						}
					}
				}
			}
			.onAppear {
				if name.isEmpty {
					focusedField = .name
				}
			}
		}
	}
}

// MARK: - Helpers

private extension CreateStackView.CreatorSection.NetworkView {
	// Not validated once saved, as the network is already in the stack while the sheet is dismissing
	var isNameTaken: Bool {
		!isSaved && viewModel.isNetworkNameTaken(name, excluding: network?.id)
	}

	var canSave: Bool {
		!name.isReallyEmpty && !isNameTaken
	}
}

// MARK: - Actions

private extension CreateStackView.CreatorSection.NetworkView {
	func saveNetwork() {
		guard canSave else { return }

		let entry = CreateStackView.ViewModel.Network(
			name: name
				.trimmingCharacters(in: .whitespacesAndNewlines)
				.replacingOccurrences(of: " ", with: "-"),
			external: external
		)
		viewModel.saveNetwork(entry, replacing: network?.id)
		isSaved = true
		onDidSave?(entry)

		dismiss()
	}
}

// MARK: - Subtypes

private extension CreateStackView.CreatorSection.NetworkView {
	enum Field {
		case name
	}
}

// MARK: - Subviews

private extension CreateStackView.CreatorSection.NetworkView {
	struct NameSection: View {
		@Binding var name: String
		let isNameTaken: Bool
		@FocusState.Binding var focusedField: Field?
		let onSubmit: () -> Void

		var body: some View {
			NormalizedSection {
				TextField(
					String("my-network"),
					text: $name.replacing(" ", with: "-")
				)
				.focused($focusedField, equals: .name)
				.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
				.submitLabel(.done)
				.onSubmit {
					focusedField = nil
					onSubmit()
				}
			} header: {
				Text("CreateStackView.CreatorSection.NetworkView.NameSection.Header")
			} footer: {
				if isNameTaken {
					Text("CreateStackView.CreatorSection.NetworkView.NameSection.Taken")
						.foregroundStyle(.red)
				}
			}
		}
	}

	struct ExternalToggleSection: View {
		@Binding var external: Bool

		var body: some View {
			NormalizedSection {
				Toggle("CreateStackView.CreatorSection.NetworkView.ExternalToggleSection.External", isOn: $external)
					.tint(.accentColor)
			} footer: {
				Text("CreateStackView.CreatorSection.NetworkView.ExternalToggleSection.Footer")
			}
		}
	}
}

// MARK: - Previews

#Preview("Add Network") {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	NavigationStack {
		CreateStackView.CreatorSection.NetworkView(network: nil)
	}
	.environment(CreateStackView.ViewModel(portainerStore: portainerStore))
}

#Preview("Edit Network") {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	let network = CreateStackView.ViewModel.Network(name: "my-network", external: true)
	NavigationStack {
		CreateStackView.CreatorSection.NetworkView(network: network)
	}
	.environment(CreateStackView.ViewModel(portainerStore: portainerStore))
}
