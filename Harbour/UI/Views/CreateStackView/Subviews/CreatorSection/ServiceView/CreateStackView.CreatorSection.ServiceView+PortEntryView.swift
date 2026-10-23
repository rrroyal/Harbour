//
//  CreateStackView.CreatorSection.ServiceView+PortEntryView.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

extension CreateStackView.CreatorSection.ServiceView {
	struct PortEntryView: View {
		@Environment(\.dismiss) private var dismiss

		var entry: CreateStackView.CreatorSection.ViewModel.Service.PortEntry?
		var onSave: (CreateStackView.CreatorSection.ViewModel.Service.PortEntry) -> Void
		var removeAction: () -> Void

		@State private var hostPort: UInt16?
		@State private var containerPort: UInt16?
		@State private var proto: CreateStackView.CreatorSection.ViewModel.Service.PortEntry.Proto
		@FocusState private var focusedField: Field?

		private let numberFormatter = NumberFormatter()

		init(
			entry: CreateStackView.CreatorSection.ViewModel.Service.PortEntry?,
			onSave: @escaping (CreateStackView.CreatorSection.ViewModel.Service.PortEntry) -> Void,
			removeAction: @escaping () -> Void
		) {
			self.entry = entry
			self.onSave = onSave
			self.removeAction = removeAction
			self._hostPort = State(initialValue: entry?.hostPort)
			self._containerPort = State(initialValue: entry?.containerPort)
			self._proto = State(initialValue: entry?.proto ?? .tcp)
		}

		var body: some View {
			Form {
				NormalizedSection {
					TextField(
						String("8080"),
						value: $hostPort,
						formatter: numberFormatter
					)
					.focused($focusedField, equals: .hostPort)
					.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
					#if os(iOS)
					.keyboardType(.numberPad)
					.submitLabel(.next)
					#endif
					.onSubmit {
						focusedField = .containerPort
					}
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.PortEntryView.Host.Header")
				} footer: {
					Text("CreateStackView.CreatorSection.ServiceView.PortEntryView.Host.Footer")
				}

				NormalizedSection {
					TextField(
						String("80"),
						value: $containerPort,
						formatter: numberFormatter
					)
					.focused($focusedField, equals: .containerPort)
					.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
					#if os(iOS)
					.keyboardType(.numberPad)
					.submitLabel(.done)
					#endif
					.onSubmit { focusedField = nil }
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.PortEntryView.Container.Header")
				} footer: {
					Text("CreateStackView.CreatorSection.ServiceView.PortEntryView.Container.Footer")
				}
			}
			.formStyle(.grouped)
			.scrollDisabled(true)
			.scrollDismissesKeyboard(.interactively)
			.safeAreaInset(edge: .top) {
				Picker("CreateStackView.CreatorSection.ServiceView.PortEntryView.Protocol", selection: $proto) {
					ForEach(CreateStackView.CreatorSection.ViewModel.Service.PortEntry.Proto.allCases, id: \.self) { p in
						Text(p.rawValue.uppercased())
							.tag(p)
					}
				}
				.labelsHidden()
				#if os(iOS)
				.pickerStyle(.segmented)
				#endif
				.padding(.top)
				.padding(.horizontal)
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
			.onAppear {
				if hostPort == nil {
					focusedField = .hostPort
				}
			}
		}
	}
}

// MARK: - Helpers

private extension CreateStackView.CreatorSection.ServiceView.PortEntryView {
	var canSave: Bool {
		hostPort ?? 0 > 0 && containerPort ?? 0 > 0
	}
}

// MARK: - Actions

private extension CreateStackView.CreatorSection.ServiceView.PortEntryView {
	func saveEntry() {
		guard canSave, let hostPort, let containerPort else { return }

		let entry = CreateStackView.CreatorSection.ViewModel.Service.PortEntry(
			hostPort: hostPort,
			containerPort: containerPort,
			proto: proto
		)
		onSave(entry)

		dismiss()
	}
}

// MARK: - Subtypes

private extension CreateStackView.CreatorSection.ServiceView.PortEntryView {
	enum Field {
		case hostPort
		case containerPort
	}
}

// MARK: - Previews

#Preview("Create") {
	CreateStackView.CreatorSection.ServiceView.PortEntryView(
		entry: nil,
		onSave: { _ in },
		removeAction: { }
	)
}

#Preview("Edit") {
	CreateStackView.CreatorSection.ServiceView.PortEntryView(
		entry: .init(hostPort: 8080, containerPort: 80, proto: .tcp),
		onSave: { _ in },
		removeAction: { }
	)
}
