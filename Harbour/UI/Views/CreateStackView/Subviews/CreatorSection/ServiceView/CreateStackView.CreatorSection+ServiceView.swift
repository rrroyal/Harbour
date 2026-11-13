//
//  CreateStackView.CreatorSection+ServiceView.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

extension CreateStackView.CreatorSection {
	struct ServiceView: View {
		@Environment(CreateStackView.ViewModel.self) private var viewModel
		@Environment(\.dismiss) private var dismiss

		var service: CreateStackView.ViewModel.Service?

		@State private var editedService: CreateStackView.ViewModel.Service
		@State private var presentedSheet: Sheet?
		@State private var isRemoveConfirmationPresented = false
		@State private var isSaved = false
		@FocusState private var focusedField: Field?

		init(service: CreateStackView.ViewModel.Service?) {
			self.service = service
			self._editedService = State(
				initialValue: service ?? .init(
					serviceName: "",
					image: "",
					environment: [],
					labels: [],
					volumes: [],
					ports: [],
					networks: []
				)
			)
		}

		var body: some View {
			Form {
				GeneralSection(
					service: $editedService,
					isServiceNameTaken: isServiceNameTaken,
					focusedField: $focusedField
				)

				KeyValueSection(
					entries: editedService.environment,
					header: "CreateStackView.CreatorSection.ServiceView.EnvironmentSection.Header",
					addLabel: "CreateStackView.AddEnvironmentValue",
					onAdd: { presentedSheet = .editEnvironment(nil) },
					onEdit: { presentedSheet = .editEnvironment($0) },
					onRemove: { entry in
						editedService.removeEnvironmentEntry(entry)
					}
				)

				KeyValueSection(
					entries: editedService.labels,
					header: "CreateStackView.CreatorSection.ServiceView.LabelsSection.Header",
					addLabel: "CreateStackView.CreatorSection.ServiceView.Labels.Add.Title",
					onAdd: { presentedSheet = .editLabel(nil) },
					onEdit: { presentedSheet = .editLabel($0) },
					onRemove: { entry in
						editedService.removeLabel(entry)
					}
				)

				VolumesSection(
					volumes: $editedService.volumes,
					onAdd: { presentedSheet = .editVolume(nil) },
					onEdit: { presentedSheet = .editVolume($0) },
					onRemove: { volume in
						editedService.removeVolume(volume)
					}
				)

				PortsSection(
					ports: $editedService.ports,
					onAdd: { presentedSheet = .editPort(nil) },
					onEdit: { presentedSheet = .editPort($0) },
					onRemove: { port in
						editedService.removePort(port)
					}
				)

				NetworksSection(
					selectedNetworkIDs: .init {
						Set(editedService.networks.map(\.id))
					} set: { networkIDs in
						editedService.networks = viewModel.networks.filter { networkIDs.contains($0.id) }.sorted(by: \.name)
					},
					availableNetworks: viewModel.networks,
					onAdd: { presentedSheet = .editNetwork(nil) },
					onEdit: { presentedSheet = .editNetwork($0) },
					onRemove: { network in
						editedService.removeNetwork(network)
					}
				)
			}
			.formStyle(.grouped)
			.scrollDismissesKeyboard(.interactively)
			.navigationTitle(service != nil ? "CreateStackView.CreatorSection.ServiceView.Title.Edit" : "CreateStackView.CreatorSection.ServiceView.Title.Add")
			#if os(iOS)
			.navigationBarTitleDisplayMode(.inline)
			#endif
			.toolbar {
				ToolbarItem(placement: .confirmationAction) {
					Button {
						saveService()
					} label: {
						Label(
							service != nil ? "Generic.Save" : "Generic.Add",
							systemImage: service != nil ? SFSymbol.apply : SFSymbol.plus
						)
					}
					.buttonStyle(.borderedProminent)
					.keyboardShortcut(.defaultAction)
					.disabled(!canSave)
					.animation(.default, value: canSave)
				}

				if let service {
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
							Text("CreateStackView.CreatorSection.RemoveServiceAlert.Title ServiceName:\(service.serviceName)"),
							isPresented: $isRemoveConfirmationPresented,
							removeLabel: Text("CreateStackView.CreatorSection.RemoveServiceAlert.Remove"),
							message: viewModel.shouldCreateNewStack ? nil : Text("CreateStackView.CreatorSection.RemoveServiceAlert.Message")
						) {
							viewModel.removeService(service)
							dismiss()
						}
					}
				}
			}
			.animation(.default, value: editedService.environment)
			.animation(.default, value: editedService.volumes)
			.animation(.default, value: editedService.ports)
			.animation(.default, value: editedService.networks)
			.sheet(item: $presentedSheet, content: sheetContent)
//			.onAppear {
//				if service == nil {
//					focusedField = .name
//				}
//			}
		}
	}
}

// MARK: - Helpers

private extension CreateStackView.CreatorSection.ServiceView {
	// Not validated once saved, as the service is already in the stack while the sheet is dismissing
	var isServiceNameTaken: Bool {
		!isSaved && viewModel.isServiceNameTaken(editedService.serviceName, excluding: service?.id)
	}

	var canSave: Bool {
		!editedService.serviceName.isReallyEmpty && !editedService.image.isReallyEmpty && !isServiceNameTaken
	}
}

// MARK: - Actions

private extension CreateStackView.CreatorSection.ServiceView {
	func saveService() {
		guard canSave else { return }

		var editedService = editedService
		editedService.serviceName = editedService.serviceName.replacingOccurrences(of: " ", with: "-")
		editedService.image = editedService.image.replacingOccurrences(of: " ", with: "-")
		// Networks may have been removed while editing the service
		editedService.networks.removeAll { network in !viewModel.networks.contains { $0.id == network.id } }

		viewModel.saveService(editedService, replacing: service?.id)
		isSaved = true

		dismiss()
	}
}

// MARK: - Types

extension CreateStackView.CreatorSection.ServiceView {
	enum Field {
		case serviceName
		case containerName
		case image
	}
}

// MARK: - Subviews

private extension CreateStackView.CreatorSection.ServiceView {
	@ViewBuilder
	func sheetContent(for sheet: Sheet) -> some View {
		Group {
			switch sheet {
			case .editEnvironment(let entry):
				EditEnvironmentSheetContentView(
					entry: entry,
					environment: $editedService.environment,
					suggestions: .init(
						value: viewModel.stackEnvironment.map { "$\($0.key)" } // suggest environment keys from the stack
					)
				)
			case .editLabel(let entry):
				EditLabelSheetContentView(entry: entry, labels: $editedService.labels)
			case .editVolume(let volume):
				EditVolumeSheetContentView(volume: volume, volumes: $editedService.volumes)
			case .editPort(let port):
				EditPortSheetContentView(port: port, ports: $editedService.ports)
			case .editNetwork(let network):
				EditNetworkSheetContentView(network: network) { newNetwork in
					if let network {
						// Renamed - replace the network if it's selected
						if let index = editedService.networks.firstIndex(where: { $0.id == network.id }) {
							editedService.networks[index] = newNetwork
						}
					} else {
						editedService.networks.append(newNetwork)
					}
				}
			}
		}
		.modifier(CreateStackView.CreatorSection.StyledSheetViewModifier())
	}
}

// MARK: - Previews

#Preview("Add Service") {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	NavigationStack {
		CreateStackView.CreatorSection.ServiceView(service: nil)
	}
	.environment(CreateStackView.ViewModel(portainerStore: portainerStore))
}

#Preview("Edit Service") {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	let service = CreateStackView.ViewModel.Service(
		serviceName: "nginx",
		image: "nginx:latest",
		environment: [
			.init(key: "ENV_VAR", value: "value")
		],
		labels: [
			.init(key: "com.example.label", value: "label_value")
		],
		volumes: [
			.init(source: "/data", target: "/usr/share/nginx/html")
		],
		ports: [
			.init(
				hostPort: 8080,
				containerPort: 80,
				proto: .tcp
			)
		],
		networks: []
	)

	NavigationStack {
		CreateStackView.CreatorSection.ServiceView(service: service)
	}
	.environment(CreateStackView.ViewModel(portainerStore: portainerStore))
}
