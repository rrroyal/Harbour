//
//  CreateStackView.CreatorSection.ServiceView+VolumeView.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

extension CreateStackView.CreatorSection.ServiceView {
	struct VolumeView: View {
		@Environment(\.dismiss) private var dismiss

		var entry: CreateStackView.CreatorSection.ViewModel.Service.Volume?
		var onSave: (CreateStackView.CreatorSection.ViewModel.Service.Volume) -> Void
		var removeAction: () -> Void

		@State private var source: String
		@State private var target: String
		@FocusState private var focusedField: Field?

		init(
			entry: CreateStackView.CreatorSection.ViewModel.Service.Volume?,
			onSave: @escaping (CreateStackView.CreatorSection.ViewModel.Service.Volume) -> Void,
			removeAction: @escaping () -> Void
		) {
			self.entry = entry
			self.onSave = onSave
			self.removeAction = removeAction
			self._source = State(initialValue: entry?.source ?? "")
			self._target = State(initialValue: entry?.target ?? "")
		}

		var body: some View {
			Form {
				NormalizedSection {
					TextField(
						String("/data"),
						text: $source
					)
					.focused($focusedField, equals: .source)
					.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
					.submitLabel(.next)
					.onSubmit {
						focusedField = .target
					}
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.VolumeView.Source.Header")
				} footer: {
					Text("CreateStackView.CreatorSection.ServiceView.VolumeView.Source.Footer")
				}

				NormalizedSection {
					TextField(
						String("/usr/share/nginx/html"),
						text: $target
					)
					.focused($focusedField, equals: .target)
					.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
					.submitLabel(.done)
					.onSubmit {
						focusedField = nil
						if canSave {
							saveEntry()
						}
					}
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.VolumeView.Target.Header")
				} footer: {
					Text("CreateStackView.CreatorSection.ServiceView.VolumeView.Target.Footer")
				}
			}
			.formStyle(.grouped)
			.scrollDisabled(true)
			.scrollDismissesKeyboard(.interactively)
			.onAppear {
				if source.isEmpty {
					focusedField = .source
				}
			}
			.toolbar {
				ToolbarItem(placement: .primaryAction) {
					Button {
						saveEntry()
					} label: {
						Label(
							entry != nil ? "Generic.Save" : "Generic.Add",
							systemImage: entry != nil ? SFSymbol.apply : SFSymbol.plus
						)
					}
					.buttonStyle(.borderedProminent)
					.keyboardShortcut(.defaultAction)
					.disabled(!canSave)
				}

				if entry != nil {
					ToolbarItem(placement: .destructiveAction) {
						Button(role: .destructive) {
							removeAction()
							dismiss()
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
						.buttonStyle(.borderedProminent)
						.tint(.red)
					}
				}
			}
		}
	}
}

// MARK: - Helpers

private extension CreateStackView.CreatorSection.ServiceView.VolumeView {
	var canSave: Bool {
		!source.isReallyEmpty && !target.isReallyEmpty
	}
}

// MARK: - Actions

private extension CreateStackView.CreatorSection.ServiceView.VolumeView {
	func saveEntry() {
		guard canSave else { return}

		let source = source
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.replacingOccurrences(of: " ", with: "-")
		let target = target
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.replacingOccurrences(of: " ", with: "-")

		let entry = CreateStackView.CreatorSection.ViewModel.Service.Volume(
			source: source,
			target: target
		)
		onSave(entry)

		dismiss()
	}
}

// MARK: - Subtypes

private extension CreateStackView.CreatorSection.ServiceView.VolumeView {
	enum Field {
		case source
		case target
	}
}
